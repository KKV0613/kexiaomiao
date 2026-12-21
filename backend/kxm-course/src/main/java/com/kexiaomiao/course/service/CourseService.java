package com.kexiaomiao.course.service;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.baomidou.mybatisplus.extension.plugins.pagination.Page;
import com.kexiaomiao.api.dto.CourseSaveRequest;
import com.kexiaomiao.common.config.KxmCommonProperties;
import com.kexiaomiao.common.context.UserContext;
import com.kexiaomiao.common.exception.BizException;
import com.kexiaomiao.common.security.LoginUser;
import com.kexiaomiao.common.web.PageResult;
import com.kexiaomiao.course.dto.ChapterSaveRequest;
import com.kexiaomiao.course.entity.Course;
import com.kexiaomiao.course.entity.CourseChapter;
import com.kexiaomiao.course.entity.CourseMember;
import com.kexiaomiao.course.entity.CourseTeaching;
import com.kexiaomiao.course.mapper.CourseChapterMapper;
import com.kexiaomiao.course.mapper.CourseMapper;
import com.kexiaomiao.course.mapper.CourseMemberMapper;
import com.kexiaomiao.course.mapper.CourseTeachingMapper;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;

import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.List;
import java.util.Objects;

/**
 * 课程建设（F8 / A1）。
 *
 * 可见性口径（对齐任务书「公开信息浏览」「学生只能看到已上架课程」「避免误操作他人数据」）：
 * - 管理员：全部课程，可管理任意课程与章节
 * - 教师：已上架课程 + 自己创建的课程（ownerId，空则回退 creator）；只能改/上架/删除自己的课程
 * - 学生与未登录访客：只看到已上架（courseStatus=0）的课程
 *
 * 状态：0 已上架 / 1 已下架（新建默认 1 未上架，编排好章节再上架）
 */
@Service
@RequiredArgsConstructor
public class CourseService {

    /** 课程分类（"维护课程分类标签体系"的轻量落地：统一目录，前端可另填自定义分类） */
    public static final List<String> CATEGORIES = List.of("计算机", "数学", "外语", "文学", "经济管理", "艺术设计", "其他");

    private final CourseMapper courseMapper;
    private final CourseTeachingMapper teachingMapper;
    private final CourseMemberMapper courseMemberMapper;
    private final CourseChapterMapper chapterMapper;
    private final KxmCommonProperties commonProperties;

    // ---------------- 读 ----------------

    public PageResult<Course> page(long pageNum, long pageSize, String keyword, Integer courseStatus, Boolean mine) {
        return page(pageNum, pageSize, keyword, courseStatus, mine, null);
    }

    /**
     * @param joined true 时只返回当前用户已加入（exam_course_member）的课程；
     *               学生端问小喵用它过滤课程，避免把未加入课程也放进下拉后再 403 报错。
     */
    public PageResult<Course> page(long pageNum, long pageSize, String keyword, Integer courseStatus,
                                   Boolean mine, Boolean joined) {
        // 分页参数归一：页码 < 1 归 1；每页 < 1 用默认 10；每页超过 Nacos 下发的 page-size-max 则封顶
        long current = Math.max(1, pageNum);
        long max = Math.max(1, commonProperties.getPageSizeMax());
        long size = pageSize < 1 ? 10 : Math.min(pageSize, max);
        Page<Course> page = new Page<>(current, size);

        LoginUser user = UserContext.get();
        LambdaQueryWrapper<Course> wrapper = new LambdaQueryWrapper<>();
        if (keyword != null && !keyword.isBlank()) {
            wrapper.like(Course::getCourseName, keyword);
        }
        if (courseStatus != null) {
            wrapper.eq(Course::getCourseStatus, courseStatus);
        }
        if (Boolean.TRUE.equals(joined)) {
            if (user == null) {
                return PageResult.of(0, List.of(), current, size);
            }
            if (!hasRole(user, "role_admin")) {
                List<Long> joinedIds = courseMemberMapper.selectList(new LambdaQueryWrapper<CourseMember>()
                                .eq(CourseMember::getUserId, user.getUserId()))
                        .stream()
                        .map(CourseMember::getCourseId)
                        .filter(Objects::nonNull)
                        .distinct()
                        .toList();
                if (joinedIds.isEmpty()) {
                    return PageResult.of(0, List.of(), current, size);
                }
                wrapper.in(Course::getId, joinedIds);
            }
        }
        if (Boolean.TRUE.equals(mine)) {
            if (user == null) {
                // 未登录没有"我的课程"，返回空集
                return PageResult.of(0, List.of(), current, size);
            }
            List<Long> taughtMine = hasRole(user, "role_teacher") ? taughtCourseIds(user.getUserId()) : List.of();
            wrapper.and(w -> w.eq(Course::getOwnerId, user.getUserId())
                    .or(o -> o.isNull(Course::getOwnerId).eq(Course::getCreator, user.getUsername()))
                    .or(!taughtMine.isEmpty(), x -> x.in(Course::getId, taughtMine)));
        } else if (user != null && hasRole(user, "role_teacher") && !hasRole(user, "role_admin")) {
            // R2：教师只能看到「自己的课程」= 自己建的 + 有授课任务的
            List<Long> taught = taughtCourseIds(user.getUserId());
            wrapper.and(w -> w.eq(Course::getOwnerId, user.getUserId())
                    .or(o -> o.isNull(Course::getOwnerId).eq(Course::getCreator, user.getUsername()))
                    .or(!taught.isEmpty(), x -> x.in(Course::getId, taught)));
        } else if (user == null) {
            wrapper.eq(Course::getCourseStatus, 0);
        }
        wrapper.orderByDesc(Course::getCreateTime).orderByDesc(Course::getId);
        Page<Course> result = courseMapper.selectPage(page, wrapper);
        return PageResult.of(result.getTotal(), result.getRecords(), result.getCurrent(), result.getSize());
    }

    public Course detail(Long id) {
        Course course = requireCourse(id);
        requireVisible(course);
        return course;
    }

    public List<CourseChapter> chapters(Long courseId) {
        // 不存在的课程沿用旧口径：返回空数组（不 500、不泄露）；存在的课程按可见性拦截未上架课程
        Course course = courseId == null ? null : courseMapper.selectById(courseId);
        if (course == null) {
            return List.of();
        }
        requireVisible(course);
        return chapterMapper.selectList(new LambdaQueryWrapper<CourseChapter>()
                .eq(CourseChapter::getCourseId, courseId)
                .orderByAsc(CourseChapter::getSort)
                .orderByAsc(CourseChapter::getId));
    }

    public List<String> categories() {
        return CATEGORIES;
    }

    // ---------------- 写：课程 ----------------

    public Long create(CourseSaveRequest request) {
        LoginUser user = UserContext.require();
        Course course = new Course();
        course.setCourseName(request.getCourseName().trim());
        course.setCollege(request.getCollege());
        course.setMajor(request.getMajor());
        course.setTeacher(request.getTeacher());
        course.setCourseDescription(request.getCourseDescription());
        course.setCateName(request.getCateName());
        course.setTags(request.getTags());
        course.setSimpleDesc(request.getSimpleDesc());
        course.setLevel(request.getLevel() == null ? 3 : request.getLevel());
        // 新建默认下架（草稿）：编好章节再上架，学生才看得到
        course.setCourseStatus(request.getCourseStatus() == null ? 1 : request.getCourseStatus());
        course.setSort(100);
        course.setIsDeleted(0);
        course.setAccessType(0);
        course.setChargeType(0);
        course.setOwnerId(user.getUserId());
        // R2：教师建课，授课教师固定为本人，不能随便填别人
        if (hasRole(user, "role_teacher") && !hasRole(user, "role_admin")) {
            course.setTeacher(user.getName());
        }
        fillAudit(course, user, true);
        courseMapper.insert(course);
        return course.getId();
    }

    public void update(Long id, CourseSaveRequest request) {
        LoginUser user = UserContext.require();
        Course course = requireCourse(id);
        requireManage(course, user);
        course.setCourseName(request.getCourseName().trim());
        if (request.getCollege() != null) course.setCollege(request.getCollege());
        if (request.getMajor() != null) course.setMajor(request.getMajor());
        if (request.getTeacher() != null) course.setTeacher(request.getTeacher());
        if (request.getCourseDescription() != null) course.setCourseDescription(request.getCourseDescription());
        if (request.getCateName() != null) course.setCateName(request.getCateName());
        if (request.getTags() != null) course.setTags(request.getTags());
        if (request.getSimpleDesc() != null) course.setSimpleDesc(request.getSimpleDesc());
        if (request.getLevel() != null) course.setLevel(request.getLevel());
        fillAudit(course, user, false);
        courseMapper.updateById(course);
    }

    public void publish(Long id) {
        changeStatus(id, 0);
    }

    public void unpublish(Long id) {
        changeStatus(id, 1);
    }

    public void delete(Long id) {
        LoginUser user = UserContext.require();
        Course course = requireCourse(id);
        requireManage(course, user);
        courseMapper.deleteById(id); // @TableLogic → is_deleted = 1
    }

    private void changeStatus(Long id, int status) {
        LoginUser user = UserContext.require();
        Course course = requireCourse(id);
        requireManage(course, user);
        course.setCourseStatus(status);
        fillAudit(course, user, false);
        courseMapper.updateById(course);
    }

    // ---------------- 写：章节 ----------------

    public Long createChapter(Long courseId, ChapterSaveRequest request) {
        LoginUser user = UserContext.require();
        Course course = requireCourse(courseId);
        requireManage(course, user);

        Integer maxSort = 0;
        List<CourseChapter> exist = chapterMapper.selectList(new LambdaQueryWrapper<CourseChapter>()
                .eq(CourseChapter::getCourseId, courseId));
        for (CourseChapter c : exist) {
            if (c.getSort() != null && c.getSort() > maxSort) {
                maxSort = c.getSort();
            }
        }
        CourseChapter ch = new CourseChapter();
        ch.setCourseId(courseId);
        ch.setTitle(request.getTitle().trim());
        ch.setChapterDesc(request.getChapterDesc());
        ch.setLevel(request.getLevel() == null ? 2 : request.getLevel());
        ch.setSort(maxSort + 1);
        ch.setIsDeleted(0);
        ch.setCreator(user.getUsername());
        ch.setOperator(user.getUsername());
        ch.setTenantCode(UserContext.tenant() == null ? "" : UserContext.tenant());
        ch.setCreateTime(LocalDateTime.now());
        ch.setUpdateTime(LocalDateTime.now());
        chapterMapper.insert(ch);
        return ch.getId();
    }

    public void updateChapter(Long courseId, Long chapterId, ChapterSaveRequest request) {
        LoginUser user = UserContext.require();
        Course course = requireCourse(courseId);
        requireManage(course, user);
        CourseChapter ch = requireChapter(courseId, chapterId);
        ch.setTitle(request.getTitle().trim());
        if (request.getChapterDesc() != null) ch.setChapterDesc(request.getChapterDesc());
        if (request.getLevel() != null) ch.setLevel(request.getLevel());
        ch.setOperator(user.getUsername());
        ch.setUpdateTime(LocalDateTime.now());
        chapterMapper.updateById(ch);
    }

    public void deleteChapter(Long courseId, Long chapterId) {
        LoginUser user = UserContext.require();
        Course course = requireCourse(courseId);
        requireManage(course, user);
        requireChapter(courseId, chapterId);
        chapterMapper.deleteById(chapterId); // @TableLogic → is_deleted = 1
    }

    // ---------------- 内部 ----------------

    private Course requireCourse(Long id) {
        Course course = id == null ? null : courseMapper.selectById(id);
        if (course == null) {
            throw BizException.of("课程不存在");
        }
        return course;
    }

    private CourseChapter requireChapter(Long courseId, Long chapterId) {
        CourseChapter ch = chapterId == null ? null : chapterMapper.selectById(chapterId);
        if (ch == null || ch.getCourseId() == null || !ch.getCourseId().equals(courseId)) {
            throw BizException.of("章节不存在");
        }
        return ch;
    }

    /** 已上架对所有人可见；未上架只有管理员与归属教师可见 */
    private void requireVisible(Course course) {
        LoginUser user = UserContext.get();
        if (course.getCourseStatus() != null && course.getCourseStatus() == 0) {
            return;
        }
        if (user != null && (hasRole(user, "role_admin") || isOwner(course, user))) {
            return;
        }
        throw BizException.forbidden("课程未上架");
    }

    private void requireManage(Course course, LoginUser user) {
        if (hasRole(user, "role_admin") || isOwner(course, user)) {
            return;
        }
        // R2：有该课程授课任务的老师也能管理（如开班、看班级成员）
        if (user != null && hasRole(user, "role_teacher")) {
            Long cnt = teachingMapper.selectCount(new LambdaQueryWrapper<CourseTeaching>()
                    .eq(CourseTeaching::getCourseId, course.getId())
                    .eq(CourseTeaching::getTeacherId, user.getUserId()));
            if (cnt != null && cnt > 0) {
                return;
            }
        }
        throw BizException.forbidden("只能管理自己的课程");
    }

    private List<Long> taughtCourseIds(Long teacherId) {
        if (teacherId == null) {
            return List.of();
        }
        List<CourseTeaching> rows = teachingMapper.selectList(new LambdaQueryWrapper<CourseTeaching>()
                .eq(CourseTeaching::getTeacherId, teacherId));
        List<Long> ids = new ArrayList<>();
        for (CourseTeaching t : rows) {
            if (t.getCourseId() != null && !ids.contains(t.getCourseId())) {
                ids.add(t.getCourseId());
            }
        }
        return ids;
    }

    // ---------------- 内部接口（给 kxm-exam 校验「试卷是不是自己的课程」） ----------------

    /** 某用户能否管理某门课程：管理员 / 课程归属教师（ownerId）/ 有该课授课任务的教师 */
    public boolean canManage(Long courseId, Long userId, boolean admin) {
        if (admin) {
            return true;
        }
        Course course = courseId == null ? null : courseMapper.selectById(courseId);
        if (course == null || userId == null) {
            return false;
        }
        if (course.getOwnerId() != null && course.getOwnerId().equals(userId)) {
            return true;
        }
        Long cnt = teachingMapper.selectCount(new LambdaQueryWrapper<CourseTeaching>()
                .eq(CourseTeaching::getCourseId, courseId)
                .eq(CourseTeaching::getTeacherId, userId));
        return cnt != null && cnt > 0;
    }

    /** 某教师可管理的课程 id 列表：自己归属的 + 有授课任务的（试卷列表按此过滤） */
    public List<Long> manageableCourseIds(Long userId) {
        if (userId == null) {
            return List.of();
        }
        List<Long> ids = new ArrayList<>();
        List<Course> owned = courseMapper.selectList(new LambdaQueryWrapper<Course>()
                .eq(Course::getOwnerId, userId));
        for (Course c : owned) {
            if (c.getId() != null) {
                ids.add(c.getId());
            }
        }
        for (Long id : taughtCourseIds(userId)) {
            if (!ids.contains(id)) {
                ids.add(id);
            }
        }
        return ids;
    }

    private boolean isOwner(Course course, LoginUser user) {
        if (user == null) {
            return false;
        }
        if (course.getOwnerId() != null) {
            return course.getOwnerId().equals(user.getUserId());
        }
        return course.getCreator() != null && course.getCreator().equals(user.getUsername());
    }

    private boolean hasRole(LoginUser user, String role) {
        return user != null && user.getRoles() != null && user.getRoles().contains(role);
    }

    private void fillAudit(Course course, LoginUser user, boolean isCreate) {
        String name = user == null || user.getUsername() == null ? "system" : user.getUsername();
        LocalDateTime now = LocalDateTime.now();
        if (isCreate) {
            course.setCreator(name);
            course.setCreateTime(now);
            course.setTenantCode(UserContext.tenant() == null ? "" : UserContext.tenant());
        }
        course.setOperator(name);
        course.setUpdateTime(now);
    }
}