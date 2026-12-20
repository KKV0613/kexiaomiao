package com.kexiaomiao.course.service;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.kexiaomiao.common.context.UserContext;
import com.kexiaomiao.common.exception.BizException;
import com.kexiaomiao.common.security.LoginUser;
import com.kexiaomiao.common.web.PageResult;
import com.kexiaomiao.common.web.Result;
import com.kexiaomiao.course.client.MessageClient;
import com.kexiaomiao.course.client.SystemCohortClient;
import com.kexiaomiao.course.dto.*;
import com.kexiaomiao.course.entity.*;
import com.kexiaomiao.course.mapper.*;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.apache.poi.ss.usermodel.*;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.multipart.MultipartFile;

import java.io.InputStream;
import java.security.SecureRandom;
import java.time.LocalDateTime;
import java.util.*;

/**
 * 排课 / 授课任务（R1+R2）。
 * - 管理员排课：课程 × 教师 × 行政班 × 学期 + 结构化多时间段（slotsJson）；也支持 Excel 导入。
 * - 一门课可由多位老师分别教不同班；一位老师也可教多门课。
 * - 教师「我的授课」：按 teacher_id 只看到自己的排课，可「开班」生成 1 个教学班（8 位邀请码，仅本行政班有效）。
 * - 学生课表：只看到本行政班排课；老师开班后可一键「申请加入」。
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class TeachingService {

    private static final String ROLE_TEACHER = "role_teacher";
    private static final String ROLE_ADMIN = "role_admin";
    private static final List<String> SECTIONS = List.of("1-2", "3-4", "5-6", "7-8", "9-10");
    private static final String[] WEEKDAY_NAMES = {"", "周一", "周二", "周三", "周四", "周五", "周六", "周日"};
    private static final String CODE_ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";
    private static final SecureRandom RANDOM = new SecureRandom();
    private static final ObjectMapper JSON = new ObjectMapper();

    private final CourseTeachingMapper teachingMapper;
    private final CourseMapper courseMapper;
    private final CourseClassMapper classMapper;
    private final CourseClassMemberMapper classMemberMapper;
    private final CourseMemberMapper courseMemberMapper;
    private final SystemCohortClient systemClient;
    private final MessageClient messageClient;

    // ---------------- 管理员：排课 CRUD ----------------

    public PageResult<TeachingVO> page(long pageNum, long pageSize, String keyword, String term) {
        long current = Math.max(1, pageNum);
        long size = pageSize < 1 ? 10 : Math.min(pageSize, 100);
        LambdaQueryWrapper<CourseTeaching> qw = new LambdaQueryWrapper<>();
        if (keyword != null && !keyword.isBlank()) {
            String kw = keyword.trim();
            qw.and(w -> w.like(CourseTeaching::getCourseName, kw)
                    .or().like(CourseTeaching::getTeacherName, kw)
                    .or().like(CourseTeaching::getCohortName, kw));
        }
        if (term != null && !term.isBlank()) {
            qw.eq(CourseTeaching::getTerm, term.trim());
        }
        qw.orderByDesc(CourseTeaching::getId);
        List<CourseTeaching> all = teachingMapper.selectList(qw);
        long total = all.size();
        int from = (int) Math.min((long) total, (current - 1) * size);
        int to = (int) Math.min(total, from + size);
        if (from >= to) {
            return PageResult.of(total, List.of(), current, size);
        }
        List<TeachingVO> list = new ArrayList<>();
        for (CourseTeaching t : all.subList(from, to)) {
            list.add(toVO(t));
        }
        return PageResult.of(total, list, current, size);
    }

    @Transactional(rollbackFor = Exception.class)
    public TeachingVO create(TeachingSaveRequest req) {
        String term = req.getTerm().trim();
        Course course = courseMapper.selectById(req.getCourseId());
        if (course == null) {
            throw BizException.of("课程不存在");
        }
        InnerUserInfoDTO teacher = requireTeacher(req.getTeacherId());
        InnerCohortDTO cohort = requireCohort(req.getCohortId());
        checkDuplicate(course.getId(), cohort.getId(), term, null);

        List<TeachingSlot> slots = normalizeSlots(req.getSlots());
        String desc = slots.isEmpty() ? trimToNull(req.getScheduleDesc()) : descOf(slots);

        LoginUser user = UserContext.require();
        LocalDateTime now = LocalDateTime.now();
        CourseTeaching t = new CourseTeaching();
        t.setCourseId(course.getId());
        t.setCourseName(course.getCourseName());
        t.setTeacherId(teacher.getId());
        t.setTeacherName(teacher.getName());
        t.setCohortId(cohort.getId());
        t.setCohortName(cohort.getCohortName());
        t.setTerm(term);
        t.setScheduleDesc(desc);
        t.setSlotsJson(slotsJson(slots));
        t.setStatus(0);
        t.setClassId(null);
        t.setCreator(user.getUsername());
        t.setCreateTime(now);
        t.setOperator(user.getUsername());
        t.setUpdateTime(now);
        t.setIsDeleted(0);
        t.setTenantCode(UserContext.tenant() == null ? "" : UserContext.tenant());
        teachingMapper.insert(t);
        return toVO(t);
    }

    @Transactional(rollbackFor = Exception.class)
    public TeachingVO update(Long id, TeachingUpdateRequest req) {
        CourseTeaching t = requireTeaching(id);
        String newTerm = req.getTerm() == null ? t.getTerm() : req.getTerm().trim();
        if (newTerm == null || newTerm.isEmpty()) {
            throw BizException.badRequest("学期不能为空");
        }
        if (!newTerm.equals(t.getTerm())) {
            checkDuplicate(t.getCourseId(), t.getCohortId(), newTerm, t.getId());
            t.setTerm(newTerm);
        }
        if (req.getSlots() != null) {
            List<TeachingSlot> slots = normalizeSlots(req.getSlots());
            if (slots.isEmpty()) {
                t.setSlotsJson(null);
                t.setScheduleDesc(trimToNull(req.getScheduleDesc()));
            } else {
                t.setSlotsJson(slotsJson(slots));
                t.setScheduleDesc(descOf(slots));
            }
        } else if (req.getScheduleDesc() != null) {
            t.setScheduleDesc(trimToNull(req.getScheduleDesc()));
        }
        t.setOperator(UserContext.require().getUsername());
        t.setUpdateTime(LocalDateTime.now());
        teachingMapper.updateById(t);
        return toVO(t);
    }

    @Transactional(rollbackFor = Exception.class)
    public void delete(Long id) {
        CourseTeaching t = requireTeaching(id);
        if (t.getClassId() != null) {
            throw BizException.of("已开教学班，不能删除排课");
        }
        teachingMapper.deleteById(id);
    }

    // ---------------- 教师：我的授课 + 开班 ----------------

    public List<TeachingVO> mine() {
        Long me = UserContext.require().getUserId();
        List<CourseTeaching> rows = teachingMapper.selectList(new LambdaQueryWrapper<CourseTeaching>()
                .eq(CourseTeaching::getTeacherId, me)
                .orderByDesc(CourseTeaching::getId));
        List<TeachingVO> out = new ArrayList<>();
        for (CourseTeaching t : rows) {
            TeachingVO vo = toVO(t);
            // R5-3 课表建议开班：回填本行政班应到人数（取不到不影响列表）
            if (t.getCohortId() != null) {
                try {
                    Result<List<Long>> r = systemClient.studentIds(t.getCohortId());
                    vo.setCohortStudentCount(r == null || r.getData() == null ? 0 : r.getData().size());
                } catch (Exception ignored) {
                }
            }
            out.add(vo);
        }
        return out;
    }

    /** 教师针对自己的授课任务开班：一门课（某班）一个教学班，出 8 位邀请码，仅本行政班学生有效 */
    @Transactional(rollbackFor = Exception.class)
    public TeachingVO openClass(Long id) {
        LoginUser user = UserContext.require();
        CourseTeaching t = requireTeaching(id);
        boolean admin = user.getRoles() != null && user.getRoles().contains(ROLE_ADMIN);
        if (!admin && (t.getTeacherId() == null || !t.getTeacherId().equals(user.getUserId()))) {
            throw BizException.forbidden("只能给自己授课的班级开班");
        }
        if (t.getClassId() != null) {
            throw BizException.of("该授课已开班，不能重复开班");
        }
        Course course = courseMapper.selectById(t.getCourseId());
        if (course == null) {
            throw BizException.of("课程不存在");
        }
        LocalDateTime now = LocalDateTime.now();
        CourseClass c = new CourseClass();
        c.setCourseId(t.getCourseId());
        c.setClassName(t.getCohortName() + "·" + t.getCourseName());
        c.setTeachingId(t.getId());
        c.setCohortId(t.getCohortId());
        c.setCohortName(t.getCohortName());
        c.setTeacherId(t.getTeacherId());
        c.setStatus(0);
        c.setCreator(user.getUsername());
        c.setCreateTime(now);
        c.setOperator(user.getUsername());
        c.setUpdateTime(now);
        c.setIsDeleted(0);
        c.setTenantCode(UserContext.tenant() == null ? "" : UserContext.tenant());
        insertWithUniqueCode(c);
        t.setClassId(c.getId());
        t.setStatus(1);
        t.setOperator(user.getUsername());
        t.setUpdateTime(now);
        teachingMapper.updateById(t);
        return toVO(t);
    }

    // ---------------- 学生：课表 + 一键加入 ----------------

    public List<TimetableVO> timetable() {
        Long me = UserContext.require().getUserId();
        InnerUserInfoDTO info = safeUserInfo(me);
        if (info == null || info.getCohortId() == null) {
            return List.of();
        }
        List<CourseTeaching> rows = teachingMapper.selectList(new LambdaQueryWrapper<CourseTeaching>()
                .eq(CourseTeaching::getCohortId, info.getCohortId())
                .orderByAsc(CourseTeaching::getId));
        List<TimetableVO> out = new ArrayList<>();
        for (CourseTeaching t : rows) {
            TimetableVO v = new TimetableVO();
            v.setId(t.getId());
            v.setCourseId(t.getCourseId());
            v.setCourseName(t.getCourseName());
            v.setTeacherId(t.getTeacherId());
            v.setTeacherName(t.getTeacherName());
            v.setTerm(t.getTerm());
            v.setScheduleDesc(t.getScheduleDesc());
            v.setSlots(parseSlots(t.getSlotsJson()));
            v.setStatus(t.getStatus());
            v.setClassId(t.getClassId());
            boolean joined = false;
            if (t.getClassId() != null) {
                CourseClass c = classMapper.selectById(t.getClassId());
                v.setClassName(c == null ? null : c.getClassName());
                joined = classMemberMapper.selectCount(new LambdaQueryWrapper<CourseClassMember>()
                        .eq(CourseClassMember::getClassId, t.getClassId())
                        .eq(CourseClassMember::getUserId, me)) > 0;
            }
            v.setJoined(joined);
            out.add(v);
        }
        return out;
    }

    /** 学生从课表一键申请加入本班教学班（方案 A）：必须是本行政班 + 老师已开班 */
    @Transactional(rollbackFor = Exception.class)
    public MyClassVO joinByTeaching(Long teachingId) {
        LoginUser user = UserContext.require();
        CourseTeaching t = requireTeaching(teachingId);
        if (t.getClassId() == null) {
            throw BizException.of("老师还没开教学班，暂时不能加入");
        }
        InnerUserInfoDTO info = safeUserInfo(user.getUserId());
        if (info == null || info.getCohortId() == null) {
            throw BizException.of("你还未分配行政班，不能加入课程");
        }
        if (t.getCohortId() == null || !t.getCohortId().equals(info.getCohortId())) {
            throw BizException.forbidden("这门课不是你们班的，不能加入");
        }
        CourseClass c = classMapper.selectById(t.getClassId());
        if (c == null) {
            throw BizException.of("教学班不存在");
        }
        Long exist = classMemberMapper.selectCount(new LambdaQueryWrapper<CourseClassMember>()
                .eq(CourseClassMember::getClassId, c.getId())
                .eq(CourseClassMember::getUserId, user.getUserId()));
        if (exist != null && exist > 0) {
            throw BizException.of("你已加入该课程");
        }
        LocalDateTime now = LocalDateTime.now();
        CourseClassMember m = new CourseClassMember();
        m.setClassId(c.getId());
        m.setCourseId(c.getCourseId());
        m.setUserId(user.getUserId());
        m.setJoinedAt(now);
        try {
            classMemberMapper.insert(m);
        } catch (DuplicateKeyException e) {
            throw BizException.of("你已加入该课程");
        }
        ensureCourseMember(c.getCourseId(), user.getUserId(), user.getUsername());
        notifyJoinByTeaching(c, info);
        MyClassVO vo = new MyClassVO();
        vo.setClassId(c.getId());
        vo.setCourseId(c.getCourseId());
        vo.setClassName(c.getClassName());
        vo.setCourseName(t.getCourseName());
        vo.setInviteCode(c.getInviteCode());
        vo.setTeacherName(t.getTeacherName());
        vo.setCohortName(c.getCohortName());
        vo.setJoinedAt(now);
        return vo;
    }

    /**
     * R5-3：学生从课表一键入班后，给授课教师发站内消息（当前已加入 X / 应到 Y / 还差 Z）。
     * 发送失败不影响入班。
     */
    private void notifyJoinByTeaching(CourseClass c, InnerUserInfoDTO info) {
        Long teacherId = c.getTeacherId();
        if (teacherId == null) {
            return;
        }
        try {
            String name = info != null && info.getName() != null && !info.getName().isBlank() ? info.getName() : "一位同学";
            String ident = info != null && info.getIdentifier() != null && !info.getIdentifier().isBlank()
                    ? "（" + info.getIdentifier() + "）" : "";
            List<CourseClassMember> current = classMemberMapper.selectList(new LambdaQueryWrapper<CourseClassMember>()
                    .eq(CourseClassMember::getClassId, c.getId()));
            Set<Long> joinedIds = new HashSet<>();
            for (CourseClassMember m : current) {
                joinedIds.add(m.getUserId());
            }
            StringBuilder content = new StringBuilder();
            content.append(name).append(ident).append(" 加入了「").append(c.getClassName()).append("」，当前已加入 ")
                    .append(joinedIds.size()).append(" 人");
            if (c.getCohortId() != null) {
                try {
                    Result<List<Long>> r = systemClient.studentIds(c.getCohortId());
                    List<Long> ids = r == null || r.getData() == null ? List.of() : r.getData();
                    long joinedInCohort = ids.stream().filter(joinedIds::contains).count();
                    long rest = Math.max(0, ids.size() - joinedInCohort);
                    content.append(" / 应到 ").append(ids.size()).append(" 人，还有 ").append(rest).append(" 人未加入");
                } catch (Exception ignored) {
                }
            }
            content.append("。去「班级」页查看名单吧。");
            MessageSendRequest msg = new MessageSendRequest();
            msg.setTitle("班级新成员：" + c.getClassName());
            msg.setContent(content.toString());
            msg.setType(0);
            msg.setSender("system");
            msg.setReceiverIds(List.of(teacherId));
            messageClient.send(msg);
        } catch (Exception e) {
            log.warn("课表入班通知教师失败 classId={} : {}", c.getId(), e.getMessage());
        }
    }

    // ---------------- 排课 Excel 导入 ----------------

    @Transactional(rollbackFor = Exception.class)
    public ImportResultVO importExcel(MultipartFile file) {
        List<Map<String, String>> rows = readExcel(file);
        List<String> errors = new ArrayList<>();
        int success = 0;
        InnerUserInfoDTO me = null;
        try { me = safeUserInfo(UserContext.require().getUserId()); } catch (Exception ignored) {}
        List<InnerCohortDTO> cohorts = safeCohortList();
        List<InnerTeacherDTO> teachers = safeTeacherList();
        Map<String, InnerCohortDTO> cohortByName = new HashMap<>();
        for (InnerCohortDTO c : cohorts) {
            if (c.getCohortName() != null) cohortByName.put(c.getCohortName(), c);
        }
        Map<String, InnerTeacherDTO> teacherByKey = new HashMap<>();
        for (InnerTeacherDTO t : teachers) {
            if (t.getName() != null) teacherByKey.put(t.getName(), t);
            if (t.getIdentifier() != null) teacherByKey.put(t.getIdentifier().toUpperCase(), t);
        }
        // 按 (学期,课程,教师,行政班) 合并同一门授课的多个时间段
        Map<String, CourseTeaching> groupExisting = new LinkedHashMap<>();
        Map<String, List<TeachingSlot>> groupNewSlots = new LinkedHashMap<>();
        Map<String, String[]> groupMeta = new LinkedHashMap<>();
        for (int i = 0; i < rows.size(); i++) {
            int line = i + 2;
            Map<String, String> r = rows.get(i);
            String term = val(r, "学期");
            String courseName = val(r, "课程");
            String teacherKey = val(r, "教师");
            String cohortName = val(r, "行政班");
            String weeks = val(r, "周次");
            String weekRaw = val(r, "星期");
            String sections = val(r, "节次");
            String room = val(r, "教室");
            if (term.isEmpty() && courseName.isEmpty() && cohortName.isEmpty()) {
                continue;
            }
            if (term.isEmpty() || courseName.isEmpty() || teacherKey.isEmpty() || cohortName.isEmpty()) {
                errors.add("第" + line + "行：学期/课程/教师/行政班不能为空");
                continue;
            }
            Course course = courseMapper.selectOne(new LambdaQueryWrapper<Course>()
                    .eq(Course::getCourseName, courseName).last("limit 1"));
            if (course == null) {
                errors.add("第" + line + "行：课程「" + courseName + "」不存在，请先建课");
                continue;
            }
            InnerTeacherDTO teacher = teacherByKey.get(teacherKey);
            if (teacher == null) {
                teacher = teacherByKey.get(teacherKey.toUpperCase());
            }
            if (teacher == null) {
                errors.add("第" + line + "行：教师「" + teacherKey + "」不存在（可用姓名或工号）");
                continue;
            }
            InnerCohortDTO cohort = cohortByName.get(cohortName);
            if (cohort == null) {
                errors.add("第" + line + "行：行政班「" + cohortName + "」不存在，请先在教务管理里建班");
                continue;
            }
            Integer weekday = parseWeekday(weekRaw);
            if (weekday == null) {
                errors.add("第" + line + "行：星期「" + weekRaw + "」无法识别（填周一~周日）");
                continue;
            }
            sections = sections.replace("节", "").replace(" ", "");
            if (!SECTIONS.contains(sections)) {
                errors.add("第" + line + "行：节次「" + sections + "」不支持（1-2/3-4/5-6/7-8/9-10节）");
                continue;
            }
            if (weeks.isEmpty()) {
                errors.add("第" + line + "行：周次不能为空（如 1-16）");
                continue;
            }
            String key = term + "|" + course.getId() + "|" + teacher.getUserId() + "|" + cohort.getId();
            if (!groupNewSlots.containsKey(key)) {
                // 查是否已有排课：同课程+同班+同学期
                CourseTeaching exist = teachingMapper.selectOne(new LambdaQueryWrapper<CourseTeaching>()
                        .eq(CourseTeaching::getCourseId, course.getId())
                        .eq(CourseTeaching::getCohortId, cohort.getId())
                        .eq(CourseTeaching::getTerm, term)
                        .last("limit 1"));
                if (exist != null && exist.getTeacherId() != null && !exist.getTeacherId().equals(teacher.getUserId())) {
                    errors.add("第" + line + "行：课程「" + courseName + "」在「" + cohortName + "」" + term + " 已排给 " + exist.getTeacherName() + "，不能再排给 " + teacher.getName());
                    continue;
                }
                if (exist != null) {
                    groupExisting.put(key, exist);
                }
                groupNewSlots.put(key, new ArrayList<>());
                groupMeta.put(key, new String[]{term, String.valueOf(course.getId()), courseName, String.valueOf(teacher.getUserId()), teacher.getName(), String.valueOf(cohort.getId()), cohortName});
            }
            TeachingSlot slot = new TeachingSlot(weekday, sections, weeks, room);
            groupNewSlots.get(key).add(slot);
            success++;
        }
        for (String key : groupNewSlots.keySet()) {
            List<TeachingSlot> added = groupNewSlots.get(key);
            String[] meta = groupMeta.get(key);
            CourseTeaching exist = groupExisting.get(key);
            if (exist != null) {
                List<TeachingSlot> merged = parseSlots(exist.getSlotsJson());
                for (TeachingSlot s : added) {
                    boolean dup = merged.stream().anyMatch(m -> Objects.equals(m.getWeekday(), s.getWeekday())
                            && Objects.equals(m.getSections(), s.getSections())
                            && Objects.equals(m.getWeeks(), s.getWeeks()));
                    if (!dup) merged.add(s);
                }
                exist.setSlotsJson(slotsJson(merged));
                exist.setScheduleDesc(descOf(merged));
                exist.setUpdateTime(LocalDateTime.now());
                teachingMapper.updateById(exist);
            } else {
                CourseTeaching t = new CourseTeaching();
                t.setTerm(meta[0]);
                t.setCourseId(Long.valueOf(meta[1]));
                t.setCourseName(meta[2]);
                t.setTeacherId(Long.valueOf(meta[3]));
                t.setTeacherName(meta[4]);
                t.setCohortId(Long.valueOf(meta[5]));
                t.setCohortName(meta[6]);
                t.setSlotsJson(slotsJson(added));
                t.setScheduleDesc(descOf(added));
                t.setStatus(0);
                t.setCreator(me != null && me.getIdentifier() != null ? me.getIdentifier() : "admin");
                t.setCreateTime(LocalDateTime.now());
                t.setOperator(t.getCreator());
                t.setUpdateTime(LocalDateTime.now());
                t.setIsDeleted(0);
                t.setTenantCode("gitee");
                teachingMapper.insert(t);
            }
        }
        ImportResultVO res = new ImportResultVO();
        res.setTotal(success + errors.size());
        res.setSuccessCount(success);
        res.setFailCount(errors.size());
        res.setErrors(errors);
        return res;
    }

    // ---------------- helpers ----------------

    public static List<TeachingSlot> parseSlots(String json) {
        if (json == null || json.isBlank()) {
            return new ArrayList<>();
        }
        try {
            List<TeachingSlot> list = JSON.readValue(json, new TypeReference<List<TeachingSlot>>() {});
            return list == null ? new ArrayList<>() : new ArrayList<>(list);
        } catch (Exception e) {
            return new ArrayList<>();
        }
    }

    private static String slotsJson(List<TeachingSlot> slots) {
        if (slots == null || slots.isEmpty()) {
            return null;
        }
        try {
            return JSON.writeValueAsString(slots);
        } catch (Exception e) {
            throw new IllegalStateException("时间段序列化失败", e);
        }
    }

    private static String descOf(List<TeachingSlot> slots) {
        List<String> parts = new ArrayList<>();
        List<TeachingSlot> sorted = new ArrayList<>(slots);
        sorted.sort(Comparator.comparing((TeachingSlot s) -> s.getWeekday() == null ? 0 : s.getWeekday())
                .thenComparing(s -> s.getSections() == null ? "" : s.getSections()));
        for (TeachingSlot s : sorted) {
            String wd = (s.getWeekday() != null && s.getWeekday() >= 1 && s.getWeekday() <= 7) ? WEEKDAY_NAMES[s.getWeekday()] : "周?";
            String room = s.getRoom() == null || s.getRoom().isBlank() ? "" : "·" + s.getRoom();
            parts.add(wd + " " + s.getSections() + "节（" + s.getWeeks() + "周" + room + "）");
        }
        return String.join("、", parts);
    }

    private static List<TeachingSlot> normalizeSlots(List<TeachingSlot> slots) {
        if (slots == null || slots.isEmpty()) {
            return List.of();
        }
        List<TeachingSlot> out = new ArrayList<>();
        for (TeachingSlot s : slots) {
            if (s == null) continue;
            if (s.getWeekday() == null || s.getWeekday() < 1 || s.getWeekday() > 7) {
                throw BizException.badRequest("星期不正确（1-7）");
            }
            String sec = s.getSections() == null ? "" : s.getSections().replace("节", "").trim();
            if (!SECTIONS.contains(sec)) {
                throw BizException.badRequest("节次不支持：" + s.getSections() + "（可选 1-2/3-4/5-6/7-8/9-10节）");
            }
            String weeks = s.getWeeks() == null ? "" : s.getWeeks().trim();
            if (weeks.isEmpty()) {
                throw BizException.badRequest("周次不能为空（如 1-16）");
            }
            String room = s.getRoom() == null ? "" : s.getRoom().trim();
            if (room.length() > 64) {
                throw BizException.badRequest("教室不能超过 64 个字");
            }
            out.add(new TeachingSlot(s.getWeekday(), sec, weeks, room));
        }
        return out;
    }

    private void ensureCourseMember(Long courseId, Long userId, String username) {
        Long cnt = courseMemberMapper.selectCount(new LambdaQueryWrapper<CourseMember>()
                .eq(CourseMember::getCourseId, courseId)
                .eq(CourseMember::getUserId, userId));
        if (cnt != null && cnt > 0) {
            return;
        }
        CourseMember cm = new CourseMember();
        cm.setCourseId(courseId);
        cm.setUserId(userId);
        cm.setCreator(username);
        cm.setCreateTime(LocalDateTime.now());
        cm.setOperator(username);
        cm.setUpdateTime(LocalDateTime.now());
        cm.setIsDeleted(0);
        cm.setTenantCode("gitee");
        courseMemberMapper.insert(cm);
    }

    private void insertWithUniqueCode(CourseClass c) {
        for (int i = 0; i < 6; i++) {
            c.setInviteCode(nextUniqueCode());
            try {
                classMapper.insert(c);
                return;
            } catch (DuplicateKeyException e) {
                // retry
            }
        }
        throw BizException.of("邀请码生成失败，请重试");
    }

    private String nextUniqueCode() {
        for (int i = 0; i < 10; i++) {
            StringBuilder sb = new StringBuilder(8);
            for (int j = 0; j < 8; j++) {
                sb.append(CODE_ALPHABET.charAt(RANDOM.nextInt(CODE_ALPHABET.length())));
            }
            String code = sb.toString();
            Long cnt = classMapper.selectCount(new LambdaQueryWrapper<CourseClass>()
                    .eq(CourseClass::getInviteCode, code));
            if (cnt == null || cnt == 0) {
                return code;
            }
        }
        throw BizException.of("邀请码生成失败，请重试");
    }

    private static Integer parseWeekday(String raw) {
        if (raw == null || raw.isBlank()) return null;
        String s = raw.trim().replace("星期", "周");
        for (int i = 1; i <= 7; i++) {
            if (WEEKDAY_NAMES[i].equals(s)) return i;
        }
        Map<String, Integer> m = new HashMap<>();
        for (int i = 1; i <= 7; i++) { m.put(String.valueOf(i), i); }
        String[] cn = {"一", "二", "三", "四", "五", "六", "日"};
        for (int i = 1; i <= 7; i++) { m.put(cn[i - 1], i); }
        m.put("天", 7);
        return m.get(s);
    }

    private static List<Map<String, String>> readExcel(MultipartFile file) {
        if (file == null || file.isEmpty()) {
            throw BizException.badRequest("请选择要导入的 Excel 文件");
        }
        String fn = file.getOriginalFilename() == null ? "" : file.getOriginalFilename().toLowerCase();
        if (!fn.endsWith(".xlsx") && !fn.endsWith(".xls")) {
            throw BizException.badRequest("只支持 .xlsx 或 .xls 文件");
        }
        try (InputStream in = file.getInputStream(); Workbook wb = WorkbookFactory.create(in)) {
            Sheet sheet = wb.getSheetAt(0);
            DataFormatter fmt = new DataFormatter();
            Row headerRow = sheet.getRow(0);
            if (headerRow == null) {
                throw BizException.badRequest("Excel 第一行必须是表头");
            }
            Map<Integer, String> headers = new LinkedHashMap<>();
            for (Cell c : headerRow) {
                String hv = fmt.formatCellValue(c).trim();
                if (!hv.isEmpty()) headers.put(c.getColumnIndex(), hv);
            }
            List<Map<String, String>> rows = new ArrayList<>();
            for (int ri = 1; ri <= sheet.getLastRowNum(); ri++) {
                Row row = sheet.getRow(ri);
                if (row == null) continue;
                Map<String, String> m = new LinkedHashMap<>();
                boolean any = false;
                for (Map.Entry<Integer, String> e : headers.entrySet()) {
                    Cell c = row.getCell(e.getKey());
                    String v = c == null ? "" : fmt.formatCellValue(c).trim();
                    if (!v.isEmpty()) any = true;
                    m.put(e.getValue(), v);
                }
                if (any) rows.add(m);
            }
            return rows;
        } catch (BizException e) {
            throw e;
        } catch (Exception e) {
            throw BizException.badRequest("Excel 解析失败：" + e.getMessage());
        }
    }

    private static String val(Map<String, String> r, String key) {
        String v = r.get(key);
        return v == null ? "" : v.trim();
    }

    private InnerUserInfoDTO requireTeacher(Long teacherId) {
        InnerUserInfoDTO u = safeUserInfo(teacherId);
        if (u == null || u.getRoles() == null || !u.getRoles().contains(ROLE_TEACHER)) {
            throw BizException.of("教师不存在");
        }
        return u;
    }

    private InnerCohortDTO requireCohort(Long cohortId) {
        InnerCohortDTO c = safeCohort(cohortId);
        if (c == null) {
            throw BizException.of("行政班不存在");
        }
        return c;
    }

    private void checkDuplicate(Long courseId, Long cohortId, String term, Long excludeId) {
        LambdaQueryWrapper<CourseTeaching> qw = new LambdaQueryWrapper<CourseTeaching>()
                .eq(CourseTeaching::getCourseId, courseId)
                .eq(CourseTeaching::getCohortId, cohortId)
                .eq(CourseTeaching::getTerm, term);
        if (excludeId != null) {
            qw.ne(CourseTeaching::getId, excludeId);
        }
        if (teachingMapper.selectCount(qw) > 0) {
            throw BizException.of("该课程在这个行政班本学期已排过课");
        }
    }

    private CourseTeaching requireTeaching(Long id) {
        CourseTeaching t = id == null ? null : teachingMapper.selectById(id);
        if (t == null) {
            throw BizException.of("排课不存在");
        }
        return t;
    }

    private InnerUserInfoDTO safeUserInfo(Long userId) {
        try {
            Result<InnerUserInfoDTO> r = systemClient.userInfo(userId);
            return r == null ? null : r.getData();
        } catch (Exception e) {
            log.warn("调用 system 服务取用户信息失败 userId={} : {}", userId, e.getMessage());
            throw BizException.serviceUnavailable("教务服务暂不可用，请稍后再试");
        }
    }

    private InnerCohortDTO safeCohort(Long cohortId) {
        try {
            Result<InnerCohortDTO> r = systemClient.get(cohortId);
            return r == null ? null : r.getData();
        } catch (Exception e) {
            log.warn("调用 system 服务取行政班失败 cohortId={} : {}", cohortId, e.getMessage());
            throw BizException.serviceUnavailable("教务服务暂不可用，请稍后再试");
        }
    }

    private List<InnerCohortDTO> safeCohortList() {
        try {
            Result<List<InnerCohortDTO>> r = systemClient.cohortList();
            return r == null || r.getData() == null ? List.of() : r.getData();
        } catch (Exception e) {
            throw BizException.serviceUnavailable("教务服务暂不可用，请稍后再试");
        }
    }

    private List<InnerTeacherDTO> safeTeacherList() {
        try {
            Result<List<InnerTeacherDTO>> r = systemClient.teacherList();
            return r == null || r.getData() == null ? List.of() : r.getData();
        } catch (Exception e) {
            throw BizException.serviceUnavailable("教务服务暂不可用，请稍后再试");
        }
    }

    private TeachingVO toVO(CourseTeaching t) {
        TeachingVO v = new TeachingVO();
        v.setId(t.getId());
        v.setCourseId(t.getCourseId());
        v.setCourseName(t.getCourseName());
        v.setTeacherId(t.getTeacherId());
        v.setTeacherName(t.getTeacherName());
        v.setCohortId(t.getCohortId());
        v.setCohortName(t.getCohortName());
        v.setTerm(t.getTerm());
        v.setScheduleDesc(t.getScheduleDesc());
        v.setSlots(parseSlots(t.getSlotsJson()));
        v.setStatus(t.getStatus());
        v.setClassId(t.getClassId());
        v.setCreateTime(t.getCreateTime());
        return v;
    }

    private static String trimToNull(String s) {
        if (s == null) {
            return null;
        }
        String t = s.trim();
        return t.isEmpty() ? null : t;
    }
}