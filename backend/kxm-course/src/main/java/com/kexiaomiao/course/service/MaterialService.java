package com.kexiaomiao.course.service;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.baomidou.mybatisplus.extension.plugins.pagination.Page;
import com.kexiaomiao.common.config.KxmCommonProperties;
import com.kexiaomiao.common.context.UserContext;
import com.kexiaomiao.common.exception.BizException;
import com.kexiaomiao.common.security.LoginUser;
import com.kexiaomiao.common.web.PageResult;
import com.kexiaomiao.course.config.AiKbClient;
import com.kexiaomiao.course.config.MinioStorage;
import com.kexiaomiao.course.dto.MaterialView;
import com.kexiaomiao.course.entity.Course;
import com.kexiaomiao.course.entity.CourseMaterial;
import com.kexiaomiao.course.entity.CourseMember;
import com.kexiaomiao.course.entity.KbChunk;
import com.kexiaomiao.course.entity.KbTask;
import com.kexiaomiao.course.mapper.CourseMapper;
import com.kexiaomiao.course.mapper.CourseMaterialMapper;
import com.kexiaomiao.course.mapper.CourseMemberMapper;
import com.kexiaomiao.course.mapper.KbChunkMapper;
import com.kexiaomiao.course.mapper.KbTaskMapper;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import org.springframework.web.multipart.MultipartFile;

import java.io.InputStream;
import java.security.MessageDigest;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.HashSet;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;

/**
 * 课件与知识库管理（F4）。
 *
 * 权限口径（对齐任务书「RBAC 三级隔离 / 避免误操作他人数据」与「凭课程码加入课程后浏览课件」）：
 * - 写（上传/替换/删除/重建）：管理员全量；教师仅自己课程（ownerId，空则回退 creator）
 * - 读（列表/详情/下载）：管理员；课程归属教师（含未上架）；已入课学生且课程已上架
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class MaterialService {

    private static final Set<String> ALLOWED_EXT = Set.of("pdf", "docx", "pptx", "txt", "md");
    private static final int PRESIGN_MINUTES = 15;

    private final CourseMapper courseMapper;
    private final CourseMemberMapper memberMapper;
    private final CourseMaterialMapper materialMapper;
    private final KbTaskMapper taskMapper;
    private final KbChunkMapper chunkMapper;
    private final MinioStorage storage;
    private final AiKbClient ai;
    private final KbIndexService kbIndexService;
    private final KxmCommonProperties commonProperties;

    @Value("${kxm.kb.max-bytes:52428800}")
    private long maxBytes;

    // ---------------- 写：上传 / 替换 ----------------

    public MaterialView upload(MultipartFile file, Long courseId, Long chapterId) {
        Course course = requireCourse(courseId);
        requireWrite(course);
        FileMeta meta = validate(file);

        CourseMaterial material = new CourseMaterial();
        material.setCourseId(courseId);
        material.setChapterId(chapterId);
        material.setDocId(newDocId());
        material.setVersion(1);
        meta.objectKey = objectKey(courseId, material.getDocId(), meta.ext);
        fillFile(material, meta);
        material.setStatus("QUEUED");
        LoginUser user = UserContext.require();
        material.setUploadedBy(user.getUserId());
        material.setUploaderName(user.getUsername());
        material.setCreator(user.getUsername());
        material.setOperator(user.getUsername());
        material.setCreateTime(LocalDateTime.now());
        material.setIsDeleted(0);

        storeObject(file, meta.objectKey, meta.mime);
        materialMapper.insert(material);
        kbIndexService.submit(material, 0);
        return detail(material.getId());
    }

    /** 替换：换文件、docId 重生成、version+1，旧切片与旧向量作废 */
    public MaterialView replace(Long id, MultipartFile file) {
        CourseMaterial material = requireMaterial(id);
        requireWrite(requireCourse(material.getCourseId()));
        FileMeta meta = validate(file);

        String oldDocId = material.getDocId();
        String oldKey = material.getObjectKey();
        material.setDocId(newDocId());
        material.setVersion(material.getVersion() == null ? 2 : material.getVersion() + 1);
        meta.objectKey = objectKey(material.getCourseId(), material.getDocId(), meta.ext);
        fillFile(material, meta);
        material.setStatus("QUEUED");
        material.setOperator(UserContext.require().getUsername());

        storeObject(file, meta.objectKey, meta.mime);
        materialMapper.updateById(material);

        chunkMapper.delete(new LambdaQueryWrapper<KbChunk>().eq(KbChunk::getDocId, oldDocId));
        ai.deleteDocument(oldDocId);
        if (oldKey != null && !oldKey.equals(material.getObjectKey())) {
            storage.remove(oldKey);
        }
        kbIndexService.submit(material, 0);
        return detail(id);
    }

    // ---------------- 读 ----------------

    public PageResult<MaterialView> page(Long courseId, String status, long pageNum, long pageSize) {
        Course course = requireCourse(courseId);
        requireRead(course);
        long current = Math.max(1, pageNum);
        long max = Math.max(1, commonProperties.getPageSizeMax());
        long size = pageSize < 1 ? 10 : Math.min(pageSize, max);

        LambdaQueryWrapper<CourseMaterial> w = new LambdaQueryWrapper<CourseMaterial>()
                .eq(CourseMaterial::getCourseId, courseId)
                .orderByDesc(CourseMaterial::getId);
        if (status != null && !status.isBlank()) {
            w.eq(CourseMaterial::getStatus, status.toUpperCase());
        }
        Page<CourseMaterial> page = materialMapper.selectPage(new Page<>(current, size), w);
        List<MaterialView> list = page.getRecords().stream()
                .map(m -> MaterialView.of(m, latestTask(m.getId())))
                .collect(Collectors.toList());
        return PageResult.of(page.getTotal(), list, page.getCurrent(), page.getSize());
    }

    public MaterialView detail(Long id) {
        CourseMaterial m = requireMaterial(id);
        requireRead(requireCourse(m.getCourseId()));
        return MaterialView.of(m, latestTask(m.getId()));
    }

    public Map<String, Object> downloadUrl(Long id) {
        CourseMaterial m = requireMaterial(id);
        requireRead(requireCourse(m.getCourseId()));
        Map<String, Object> data = new HashMap<>();
        data.put("url", storage.presignGet(m.getObjectKey(), PRESIGN_MINUTES));
        data.put("expiresInMinutes", PRESIGN_MINUTES);
        data.put("fileName", m.getFileName());
        return data;
    }

    // ---------------- 删 / 重建 ----------------

    public void delete(Long id) {
        CourseMaterial m = requireMaterial(id);
        requireWrite(requireCourse(m.getCourseId()));
        materialMapper.deleteById(id);      // @TableLogic → is_deleted=1
        chunkMapper.delete(new LambdaQueryWrapper<KbChunk>().eq(KbChunk::getDocId, m.getDocId()));
        ai.deleteDocument(m.getDocId());
        storage.remove(m.getObjectKey());
        log.info("课件删除 id={} docId={}", id, m.getDocId());
    }

    public MaterialView reindex(Long id) {
        CourseMaterial m = requireMaterial(id);
        requireWrite(requireCourse(m.getCourseId()));
        if ("QUEUED".equals(m.getStatus()) || "PARSING".equals(m.getStatus()) || "INDEXING".equals(m.getStatus())) {
            throw BizException.of("该课件正在建库中，请等待完成后再重建");
        }
        int retry = latestTask(id) == null ? 0 : latestTask(id).getRetryCount() + 1;
        m.setStatus("QUEUED");
        materialMapper.updateById(m);
        kbIndexService.submit(m, retry);
        return detail(id);
    }

    public PageResult<MaterialView> taskPage(Long courseId, String status, long pageNum, long pageSize) {
        LoginUser user = UserContext.require();
        boolean admin = hasRole(user, "role_admin");
        if (!admin && !hasRole(user, "role_teacher")) {
            throw BizException.forbidden("仅教师或管理员可查看知识库任务");
        }
        long current = Math.max(1, pageNum);
        long max = Math.max(1, commonProperties.getPageSizeMax());
        long size = pageSize < 1 ? 10 : Math.min(pageSize, max);

        // 口径：每个课件只展示「最新一条」任务（同一课件重建/重试会产生多条历史任务），
        // 并过滤已软删除的课件；状态筛选作用在「最新任务」的状态上，再去重分页。
        LambdaQueryWrapper<KbTask> w = new LambdaQueryWrapper<KbTask>().orderByDesc(KbTask::getId);
        if (courseId != null) {
            if (!admin) {
                requireWrite(requireCourse(courseId));
            }
            w.eq(KbTask::getCourseId, courseId);
        } else if (!admin) {
            List<Long> owned = ownedCourseIds(user);
            if (owned.isEmpty()) {
                return PageResult.of(0, new ArrayList<>(), current, size);
            }
            w.in(KbTask::getCourseId, owned);
        }
        List<KbTask> all = taskMapper.selectList(w);
        String statusFilter = status == null ? null : status.trim().toUpperCase();
        Set<Long> seen = new HashSet<>();
        List<MaterialView> views = new ArrayList<>();
        for (KbTask t : all) {
            if (!seen.add(t.getMaterialId())) {
                continue;
            }
            if (statusFilter != null && !statusFilter.isEmpty() && !statusFilter.equalsIgnoreCase(t.getStatus())) {
                continue;
            }
            CourseMaterial m = materialMapper.selectById(t.getMaterialId());
            if (m == null) {
                continue; // 课件已删除（@TableLogic 过滤）→ 不展示它的历史任务
            }
            views.add(MaterialView.of(m, t));
        }
        long total = views.size();
        int from = (int) Math.min((current - 1) * size, total);
        int to = (int) Math.min(from + size, total);
        return PageResult.of(total, new ArrayList<>(views.subList(from, to)), current, size);
    }

    // ---------------- 内部 ----------------

    private Course requireCourse(Long id) {
        if (id == null) {
            throw BizException.badRequest("课程 ID 不能为空");
        }
        Course c = courseMapper.selectById(id);
        if (c == null) {
            throw BizException.notFound("课程不存在");
        }
        return c;
    }

    private CourseMaterial requireMaterial(Long id) {
        CourseMaterial m = id == null ? null : materialMapper.selectById(id);
        if (m == null) {
            throw BizException.notFound("课件不存在");
        }
        return m;
    }

    private void requireWrite(Course course) {
        LoginUser user = UserContext.require();
        if (hasRole(user, "role_admin") || isOwner(course, user)) {
            return;
        }
        throw BizException.forbidden("只能管理自己课程的课件");
    }

    private void requireRead(Course course) {
        LoginUser user = UserContext.require();
        if (hasRole(user, "role_admin") || isOwner(course, user)) {
            return;
        }
        if (!hasRole(user, "role_student")) {
            throw BizException.forbidden("无权查看该课程课件");
        }
        if (course.getCourseStatus() == null || course.getCourseStatus() != 0) {
            throw BizException.forbidden("课程未上架，课件暂不开放");
        }
        Long cnt = memberMapper.selectCount(new LambdaQueryWrapper<CourseMember>()
                .eq(CourseMember::getCourseId, course.getId())
                .eq(CourseMember::getUserId, user.getUserId()));
        if (cnt == null || cnt == 0) {
            throw BizException.forbidden("请先加入课程再查看课件");
        }
    }

    private boolean isOwner(Course course, LoginUser user) {
        if (course.getOwnerId() != null) {
            return course.getOwnerId().equals(user.getUserId());
        }
        return course.getCreator() != null && course.getCreator().equals(user.getUsername());
    }

    private boolean hasRole(LoginUser user, String role) {
        return user.getRoles() != null && user.getRoles().contains(role);
    }

    private List<Long> ownedCourseIds(LoginUser user) {
        List<Course> courses = courseMapper.selectList(new LambdaQueryWrapper<Course>()
                .and(w -> w.eq(Course::getOwnerId, user.getUserId())
                        .or(o -> o.isNull(Course::getOwnerId).eq(Course::getCreator, user.getUsername()))));
        return courses.stream().map(Course::getId).distinct().collect(Collectors.toList());
    }

    private KbTask latestTask(Long materialId) {
        List<KbTask> list = taskMapper.selectList(new LambdaQueryWrapper<KbTask>()
                .eq(KbTask::getMaterialId, materialId)
                .orderByDesc(KbTask::getId)
                .last("limit 1"));
        return list.isEmpty() ? null : list.get(0);
    }

    private void fillFile(CourseMaterial m, FileMeta meta) {
        m.setFileName(meta.fileName);
        m.setObjectKey(meta.objectKey);
        m.setExt(meta.ext);
        m.setMime(meta.mime);
        m.setSizeBytes(meta.size);
        m.setSha256(meta.sha256);
    }

    private void storeObject(MultipartFile file, String objectKey, String mime) {
        try (InputStream in = file.getInputStream()) {
            storage.put(objectKey, in, file.getSize(), mime);
        } catch (BizException e) {
            throw e;
        } catch (Exception e) {
            throw BizException.serviceUnavailable("读取上传文件失败：" + e.getMessage());
        }
    }

    private String newDocId() {
        return UUID.randomUUID().toString().replace("-", "");
    }

    /** 文件校验 + 元信息：文件名只取 basename，ext 白名单，大小/空文件拦截 */
    private FileMeta validate(MultipartFile file) {
        if (file == null) {
            throw BizException.badRequest("缺少上传文件（字段名 file）");
        }
        if (file.isEmpty() || file.getSize() <= 0) {
            throw BizException.badRequest("上传文件为空");
        }
        if (file.getSize() > maxBytes) {
            throw BizException.badRequest("文件超过 " + (maxBytes / 1024 / 1024) + "MB 上限");
        }
        String raw = file.getOriginalFilename() == null ? "" : file.getOriginalFilename();
        String base = raw.replace('\\', '/');
        base = base.substring(base.lastIndexOf('/') + 1);
        base = base.replaceAll("[\\p{Cntrl}]", "").trim();
        int dot = base.lastIndexOf('.');
        String ext = dot < 0 ? "" : base.substring(dot + 1).toLowerCase();
        if (ext.isEmpty()) {
            throw BizException.badRequest("文件缺少扩展名，仅支持 " + ALLOWED_EXT);
        }
        if (!ALLOWED_EXT.contains(ext)) {
            if ("doc".equals(ext) || "ppt".equals(ext)) {
                throw BizException.badRequest("旧版 Office 格式（.doc/.ppt）不支持解析，请另存为 docx/pptx 后上传");
            }
            throw BizException.badRequest("不支持的文件格式 ." + ext + "，仅支持 PDF / DOCX / PPTX / TXT / MD");
        }
        if (base.isEmpty() || base.startsWith(".")) {
            base = "unnamed." + ext;
        }
        if (base.length() > 200) {
            base = base.substring(0, 200 - ext.length() - 1) + "." + ext;
        }
        FileMeta meta = new FileMeta();
        meta.fileName = base;
        meta.ext = ext;
        meta.mime = file.getContentType();
        meta.size = file.getSize();
        meta.sha256 = sha256(file);
        return meta;
    }

    private String sha256(MultipartFile file) {
        try (InputStream in = file.getInputStream()) {
            MessageDigest md = MessageDigest.getInstance("SHA-256");
            byte[] buf = new byte[8192];
            int n;
            while ((n = in.read(buf)) > 0) {
                md.update(buf, 0, n);
            }
            StringBuilder sb = new StringBuilder();
            for (byte b : md.digest()) {
                sb.append(String.format("%02x", b));
            }
            return sb.toString();
        } catch (Exception e) {
            throw BizException.serviceUnavailable("读取上传文件失败：" + e.getMessage());
        }
    }

    /** 上传元信息；objectKey 由服务端按 course/{courseId}/{docId}.{ext} 生成，前端文件名不参与路径 */
    private static class FileMeta {
        String fileName;
        String ext;
        String mime;
        long size;
        String sha256;
        String objectKey;
    }

    private String objectKey(Long courseId, String docId, String ext) {
        return "course/" + courseId + "/" + docId + "." + ext;
    }
}
