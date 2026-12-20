package com.kexiaomiao.course.service;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.kexiaomiao.common.context.UserContext;
import com.kexiaomiao.common.exception.BizException;
import com.kexiaomiao.common.security.LoginUser;
import com.kexiaomiao.course.client.SystemCohortClient;
import com.kexiaomiao.course.dto.*;
import com.kexiaomiao.course.entity.Course;
import com.kexiaomiao.course.entity.CourseClass;
import com.kexiaomiao.course.entity.CourseClassMember;
import com.kexiaomiao.course.entity.CourseMember;
import com.kexiaomiao.course.entity.CourseTeaching;
import com.kexiaomiao.course.mapper.CourseClassMapper;
import com.kexiaomiao.course.mapper.CourseClassMemberMapper;
import com.kexiaomiao.course.mapper.CourseMapper;
import com.kexiaomiao.course.mapper.CourseMemberMapper;
import com.kexiaomiao.course.mapper.CourseTeachingMapper;
import lombok.RequiredArgsConstructor;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.security.SecureRandom;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.List;

/**
 * 班级 / 邀请码 / 入班（F8 / A2）。
 *
 * 权限口径（与 A1 课程建设一致）：
 * - 建班/重置邀请码/删除班级/看成员/移除成员：管理员或课程归属教师（ownerId，空回退 creator）
 * - 凭邀请码入班/退班：仅学生（controller @RequireRoles 兜底）
 * - 入班同时写 exam_course_member（选课关系），课件可见性按它判；退班/被移除时同步回收
 */
@Service
@RequiredArgsConstructor
public class ClassService {

    /** 邀请码字母表：去掉容易看混的 I O 0 1 */
    private static final String CODE_ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";
    private static final int CODE_LEN = 8;
    private static final SecureRandom RANDOM = new SecureRandom();

    private final CourseMapper courseMapper;
    private final CourseClassMapper classMapper;
    private final CourseClassMemberMapper memberMapper;
    private final CourseMemberMapper courseMemberMapper;
    private final CourseTeachingMapper teachingMapper;
    private final SystemCohortClient systemClient;

    // ---------------- 教师端 ----------------

    public List<ClassVO> listByCourse(Long courseId) {
        LoginUser user = UserContext.require();
        Course course = requireCourse(courseId);
        requireManage(course, user);
        List<CourseClass> classes = classMapper.selectList(new LambdaQueryWrapper<CourseClass>()
                .eq(CourseClass::getCourseId, courseId)
                .orderByAsc(CourseClass::getId));
        List<ClassVO> list = new ArrayList<>();
        for (CourseClass c : classes) {
            list.add(toVO(c));
        }
        return list;
    }

    public ClassVO create(Long courseId, ClassSaveRequest req) {
        LoginUser user = UserContext.require();
        Course course = requireCourse(courseId);
        requireManage(course, user);

        CourseClass c = new CourseClass();
        c.setCourseId(courseId);
        c.setClassName(req.getClassName().trim());
        c.setStatus(0);
        c.setCreator(user.getUsername());
        c.setCreateTime(LocalDateTime.now());
        c.setOperator(user.getUsername());
        c.setUpdateTime(LocalDateTime.now());
        c.setIsDeleted(0);
        c.setTenantCode(UserContext.tenant() == null ? "" : UserContext.tenant());
        insertWithUniqueCode(c);
        return toVO(c);
    }

    public ClassVO resetCode(Long courseId, Long classId) {
        LoginUser user = UserContext.require();
        Course course = requireCourse(courseId);
        requireManage(course, user);
        CourseClass c = requireClass(courseId, classId);
        String newCode = nextUniqueCode();
        c.setInviteCode(newCode);
        c.setOperator(user.getUsername());
        c.setUpdateTime(LocalDateTime.now());
        classMapper.updateById(c);
        return toVO(c);
    }

    @Transactional(rollbackFor = Exception.class)
    public void delete(Long courseId, Long classId) {
        LoginUser user = UserContext.require();
        Course course = requireCourse(courseId);
        requireManage(course, user);
        requireClass(courseId, classId);
        int n = classMapper.deleteById(classId); // @TableLogic → is_deleted = 1
        if (n == 0) {
            throw BizException.of("班级不存在");
        }
        // 成员物理删除，班级没了其邀请码自然失效（join 查不到未删除班级）
        memberMapper.delete(new LambdaQueryWrapper<CourseClassMember>()
                .eq(CourseClassMember::getClassId, classId));
    }

    public List<ClassMemberVO> members(Long classId) {
        LoginUser user = UserContext.require();
        CourseClass c = classId == null ? null : classMapper.selectById(classId);
        if (c == null) {
            throw BizException.of("班级不存在");
        }
        requireClassManage(c, user);
        List<CourseClassMember> rows = memberMapper.selectList(new LambdaQueryWrapper<CourseClassMember>()
                .eq(CourseClassMember::getClassId, classId)
                .orderByAsc(CourseClassMember::getJoinedAt)
                .orderByAsc(CourseClassMember::getId));
        List<ClassMemberVO> list = new ArrayList<>();
        for (CourseClassMember m : rows) {
            ClassMemberVO vo = new ClassMemberVO();
            vo.setUserId(m.getUserId());
            vo.setJoinedAt(m.getJoinedAt());
            try {
                var r = systemClient.userInfo(m.getUserId());
                InnerUserInfoDTO info = r == null ? null : r.getData();
                if (info != null) {
                    vo.setName(info.getName());
                    vo.setIdentifier(info.getIdentifier());
                }
            } catch (Exception ignored) {
            }
            list.add(vo);
        }
        return list;
    }

    @Transactional(rollbackFor = Exception.class)
    public void removeMember(Long classId, Long userId) {
        LoginUser user = UserContext.require();
        CourseClass c = classId == null ? null : classMapper.selectById(classId);
        if (c == null) {
            throw BizException.of("班级不存在");
        }
        requireClassManage(c, user);
        CourseClassMember m = memberMapper.selectOne(new LambdaQueryWrapper<CourseClassMember>()
                .eq(CourseClassMember::getClassId, classId)
                .eq(CourseClassMember::getUserId, userId)
                .last("limit 1"));
        if (m == null) {
            throw BizException.of("成员不存在");
        }
        memberMapper.deleteById(m.getId());
        revokeCourseMemberIfNoClass(c.getCourseId(), userId);
    }

    // ---------------- 学生端 ----------------

    @Transactional(rollbackFor = Exception.class)
    public MyClassVO join(ClassJoinRequest req) {
        LoginUser user = UserContext.require();
        String code = req.getInviteCode().trim().toUpperCase();
        CourseClass c = classMapper.selectOne(new LambdaQueryWrapper<CourseClass>()
                .eq(CourseClass::getInviteCode, code)
                .last("limit 1"));
        if (c == null) {
            throw BizException.of("邀请码无效");
        }
        Course course = courseMapper.selectById(c.getCourseId());
        if (course == null) {
            throw BizException.of("邀请码无效");
        }
        // R2：教学班绑定行政班后，邀请码只对本行政班学生有效
        if (c.getCohortId() != null) {
            InnerUserInfoDTO info;
            try {
                var r = systemClient.userInfo(user.getUserId());
                info = r == null ? null : r.getData();
            } catch (Exception e) {
                throw BizException.serviceUnavailable("教务服务暂不可用，请稍后再试");
            }
            if (info == null || info.getCohortId() == null || !info.getCohortId().equals(c.getCohortId())) {
                throw BizException.forbidden("这个邀请码只对「" + c.getCohortName() + "」的同学有效，你不是这个班的");
            }
        }
        Long exist = memberMapper.selectCount(new LambdaQueryWrapper<CourseClassMember>()
                .eq(CourseClassMember::getClassId, c.getId())
                .eq(CourseClassMember::getUserId, user.getUserId()));
        if (exist != null && exist > 0) {
            throw BizException.of("你已加入该班级");
        }
        CourseClassMember m = new CourseClassMember();
        m.setClassId(c.getId());
        m.setCourseId(c.getCourseId());
        m.setUserId(user.getUserId());
        m.setJoinedAt(LocalDateTime.now());
        try {
            memberMapper.insert(m);
        } catch (DuplicateKeyException e) {
            throw BizException.of("你已加入该班级");
        }
        ensureCourseMember(c.getCourseId(), user);
        return toMyVO(c, course, m);
    }

    @Transactional(rollbackFor = Exception.class)
    public void quit(Long classId) {
        LoginUser user = UserContext.require();
        CourseClassMember m = classId == null ? null : memberMapper.selectOne(new LambdaQueryWrapper<CourseClassMember>()
                .eq(CourseClassMember::getClassId, classId)
                .eq(CourseClassMember::getUserId, user.getUserId())
                .last("limit 1"));
        if (m == null) {
            throw BizException.of("你不在该班级");
        }
        memberMapper.deleteById(m.getId());
        revokeCourseMemberIfNoClass(m.getCourseId(), user.getUserId());
    }

    public List<MyClassVO> my() {
        Long userId = UserContext.userId();
        List<CourseClassMember> rows = memberMapper.selectList(new LambdaQueryWrapper<CourseClassMember>()
                .eq(CourseClassMember::getUserId, userId)
                .orderByDesc(CourseClassMember::getId));
        List<MyClassVO> list = new ArrayList<>();
        for (CourseClassMember m : rows) {
            CourseClass c = classMapper.selectById(m.getClassId());
            if (c == null) {
                continue;
            }
            Course course = courseMapper.selectById(c.getCourseId());
            if (course == null) {
                continue;
            }
            list.add(toMyVO(c, course, m));
        }
        return list;
    }

    // ---------------- 内部接口（给 kxm-exam） ----------------

    public ClassInnerDTO innerGet(Long id) {
        CourseClass c = id == null ? null : classMapper.selectById(id);
        if (c == null) {
            return null;
        }
        ClassInnerDTO d = new ClassInnerDTO();
        d.setId(c.getId());
        d.setCourseId(c.getCourseId());
        d.setClassName(c.getClassName());
        d.setStatus(c.getStatus());
        d.setTeacherId(c.getTeacherId());
        d.setTeachingId(c.getTeachingId());
        d.setCohortId(c.getCohortId());
        d.setCohortName(c.getCohortName());
        Long cnt = memberMapper.selectCount(new LambdaQueryWrapper<CourseClassMember>()
                .eq(CourseClassMember::getClassId, c.getId()));
        d.setMemberCount(cnt == null ? 0 : cnt.intValue());
        return d;
    }

    /** 若干班级下的学生 userId 去重列表（按班发布时发给谁） */
    public List<Long> membersOf(List<Long> classIds) {
        if (classIds == null || classIds.isEmpty()) {
            return List.of();
        }
        List<CourseClassMember> rows = memberMapper.selectList(new LambdaQueryWrapper<CourseClassMember>()
                .in(CourseClassMember::getClassId, classIds));
        List<Long> out = new ArrayList<>();
        for (CourseClassMember m : rows) {
            if (m.getUserId() != null && !out.contains(m.getUserId())) {
                out.add(m.getUserId());
            }
        }
        return out;
    }

    /** 某学生所在全部班级 id（kxm-exam 判学生可见试卷用） */
    public List<Long> myClassIds(Long userId) {
        if (userId == null) {
            return List.of();
        }
        List<CourseClassMember> rows = memberMapper.selectList(new LambdaQueryWrapper<CourseClassMember>()
                .eq(CourseClassMember::getUserId, userId));
        List<Long> out = new ArrayList<>();
        for (CourseClassMember m : rows) {
            if (m.getClassId() != null && !out.contains(m.getClassId())) {
                out.add(m.getClassId());
            }
        }
        return out;
    }

    // ---------------- 内部 ----------------

    private Course requireCourse(Long id) {
        Course course = id == null ? null : courseMapper.selectById(id);
        if (course == null) {
            throw BizException.of("课程不存在");
        }
        return course;
    }

    private CourseClass requireClass(Long courseId, Long classId) {
        CourseClass c = classId == null ? null : classMapper.selectById(classId);
        if (c == null || c.getCourseId() == null || !c.getCourseId().equals(courseId)) {
            throw BizException.of("班级不存在");
        }
        return c;
    }

    private void requireManage(Course course, LoginUser user) {
        if (user == null) {
            throw BizException.forbidden("只能管理自己的课程");
        }
        boolean admin = user.getRoles() != null && user.getRoles().contains("role_admin");
        boolean owner;
        if (course.getOwnerId() != null) {
            owner = course.getOwnerId().equals(user.getUserId());
        } else {
            owner = course.getCreator() != null && course.getCreator().equals(user.getUsername());
        }
        if (admin || owner) {
            return;
        }
        // R2：有该课程授课任务的老师也能管理
        if (user.getRoles() != null && user.getRoles().contains("role_teacher")) {
            Long cnt = teachingMapper.selectCount(new LambdaQueryWrapper<CourseTeaching>()
                    .eq(CourseTeaching::getCourseId, course.getId())
                    .eq(CourseTeaching::getTeacherId, user.getUserId()));
            if (cnt != null && cnt > 0) {
                return;
            }
        }
        throw BizException.forbidden("只能管理自己的课程");
    }

    /** 教学班级权限：管理员 / 该班授课教师 / 课程归属教师 */
    private void requireClassManage(CourseClass c, LoginUser user) {
        if (user == null) {
            throw BizException.forbidden("无权限管理该教学班");
        }
        boolean admin = user.getRoles() != null && user.getRoles().contains("role_admin");
        if (admin) {
            return;
        }
        if (c.getTeacherId() != null && c.getTeacherId().equals(user.getUserId())) {
            return;
        }
        Course course = courseMapper.selectById(c.getCourseId());
        if (course != null) {
            boolean owner;
            if (course.getOwnerId() != null) {
                owner = course.getOwnerId().equals(user.getUserId());
            } else {
                owner = course.getCreator() != null && course.getCreator().equals(user.getUsername());
            }
            if (owner) {
                return;
            }
        }
        throw BizException.forbidden("只能管理自己的教学班");
    }

    private void insertWithUniqueCode(CourseClass c) {
        for (int i = 0; i < 6; i++) {
            c.setInviteCode(nextUniqueCode());
            try {
                classMapper.insert(c);
                return;
            } catch (DuplicateKeyException e) {
                // 极小概率撞码：重新生成
            }
        }
        throw BizException.of("邀请码生成失败，请重试");
    }

    private String nextUniqueCode() {
        for (int i = 0; i < 10; i++) {
            StringBuilder sb = new StringBuilder(CODE_LEN);
            for (int j = 0; j < CODE_LEN; j++) {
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

    /** 入班同时写选课关系：课件可见性（F4）按 exam_course_member 判 */
    private void ensureCourseMember(Long courseId, LoginUser user) {
        Long cnt = courseMemberMapper.selectCount(new LambdaQueryWrapper<CourseMember>()
                .eq(CourseMember::getCourseId, courseId)
                .eq(CourseMember::getUserId, user.getUserId()));
        if (cnt != null && cnt > 0) {
            return;
        }
        CourseMember cm = new CourseMember();
        cm.setCourseId(courseId);
        cm.setUserId(user.getUserId());
        cm.setCreator(user.getUsername());
        cm.setCreateTime(LocalDateTime.now());
        cm.setOperator(user.getUsername());
        cm.setUpdateTime(LocalDateTime.now());
        cm.setIsDeleted(0);
        cm.setTenantCode(UserContext.tenant() == null ? "" : UserContext.tenant());
        courseMemberMapper.insert(cm);
    }

    /** 退班/被移除后：该生在这门课已不属于任何班级时，回收选课关系 */
    private void revokeCourseMemberIfNoClass(Long courseId, Long userId) {
        Long remain = memberMapper.selectCount(new LambdaQueryWrapper<CourseClassMember>()
                .eq(CourseClassMember::getCourseId, courseId)
                .eq(CourseClassMember::getUserId, userId));
        if (remain != null && remain > 0) {
            return;
        }
        courseMemberMapper.delete(new LambdaQueryWrapper<CourseMember>()
                .eq(CourseMember::getCourseId, courseId)
                .eq(CourseMember::getUserId, userId));
    }

    private ClassVO toVO(CourseClass c) {
        ClassVO vo = new ClassVO();
        vo.setId(c.getId());
        vo.setCourseId(c.getCourseId());
        vo.setClassName(c.getClassName());
        vo.setInviteCode(c.getInviteCode());
        vo.setStatus(c.getStatus());
        vo.setTeachingId(c.getTeachingId());
        vo.setCohortId(c.getCohortId());
        vo.setCohortName(c.getCohortName());
        vo.setTeacherId(c.getTeacherId());
        Long cnt = memberMapper.selectCount(new LambdaQueryWrapper<CourseClassMember>()
                .eq(CourseClassMember::getClassId, c.getId()));
        vo.setMemberCount(cnt == null ? 0 : cnt.intValue());
        vo.setCreateTime(c.getCreateTime());
        return vo;
    }

    private MyClassVO toMyVO(CourseClass c, Course course, CourseClassMember m) {
        MyClassVO vo = new MyClassVO();
        vo.setClassId(c.getId());
        vo.setCourseId(c.getCourseId());
        vo.setClassName(c.getClassName());
        vo.setCourseName(course.getCourseName());
        vo.setInviteCode(c.getInviteCode());
        vo.setCohortName(c.getCohortName());
        vo.setJoinedAt(m.getJoinedAt());
        return vo;
    }
}