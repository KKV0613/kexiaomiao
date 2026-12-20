package com.kexiaomiao.system.service;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.baomidou.mybatisplus.core.conditions.update.LambdaUpdateWrapper;
import com.kexiaomiao.common.context.UserContext;
import com.kexiaomiao.common.exception.BizException;
import com.kexiaomiao.common.security.LoginUser;
import com.kexiaomiao.common.web.PageResult;
import com.kexiaomiao.system.dto.*;
import com.kexiaomiao.system.entity.SysCohort;
import com.kexiaomiao.system.entity.SysUser;
import com.kexiaomiao.system.entity.SysUserAuth;
import com.kexiaomiao.system.mapper.SysCohortMapper;
import com.kexiaomiao.system.mapper.SysUserMapper;
import com.kexiaomiao.system.mapper.SysUserAuthMapper;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDateTime;
import java.util.*;

/**
 * 行政班 + 学生分班（R1 教务基础）。
 * - 行政班：管理员维护；名称唯一；班里还有学生时禁止删除。
 * - 分班：只允许分「role_student」用户；cohortId=null 表示移出。
 */
@Service
@RequiredArgsConstructor
public class CohortService {

    private static final String ROLE_STUDENT = "role_student";
    private static final String ROLE_TEACHER = "role_teacher";

    private final SysCohortMapper cohortMapper;
    private final SysUserMapper userMapper;
    private final SysUserAuthMapper userAuthMapper;

    // ---------------- 行政班 CRUD ----------------

    public PageResult<CohortVO> page(long pageNum, long pageSize, String keyword) {
        long current = Math.max(1, pageNum);
        long size = pageSize < 1 ? 10 : Math.min(pageSize, 100);
        List<SysCohort> all = queryAll(keyword);
        long total = all.size();
        int from = (int) Math.min((long) all.size(), (current - 1) * size);
        int to = (int) Math.min((long) all.size(), from + size);
        if (from >= to) {
            return PageResult.of(total, List.of(), current, size);
        }
        List<SysCohort> slice = all.subList(from, to);
        Map<Long, Integer> counts = countStudents(slice.stream().map(SysCohort::getId).toList());
        List<CohortVO> list = new ArrayList<>();
        for (SysCohort c : slice) {
            list.add(toVO(c, counts.getOrDefault(c.getId(), 0)));
        }
        return PageResult.of(total, list, current, size);
    }

    public List<CohortVO> list() {
        List<SysCohort> all = queryAll(null);
        Map<Long, Integer> counts = countStudents(all.stream().map(SysCohort::getId).toList());
        List<CohortVO> out = new ArrayList<>();
        for (SysCohort c : all) {
            out.add(toVO(c, counts.getOrDefault(c.getId(), 0)));
        }
        return out;
    }

    @Transactional(rollbackFor = Exception.class)
    public CohortVO create(CohortSaveRequest req) {
        String name = req.getCohortName().trim();
        checkNameUnique(name, null);
        LoginUser user = UserContext.require();
        LocalDateTime now = LocalDateTime.now();
        SysCohort c = new SysCohort();
        c.setCohortName(name);
        c.setGrade(trimToNull(req.getGrade()));
        c.setMajor(trimToNull(req.getMajor()));
        c.setCollege(trimToNull(req.getCollege()));
        c.setRemark(trimToNull(req.getRemark()));
        c.setStatus(0);
        c.setCreator(user.getUsername());
        c.setCreateTime(now);
        c.setOperator(user.getUsername());
        c.setUpdateTime(now);
        c.setIsDeleted(0);
        c.setTenantCode(UserContext.tenant() == null ? "" : UserContext.tenant());
        cohortMapper.insert(c);
        return toVO(c, 0);
    }

    @Transactional(rollbackFor = Exception.class)
    public CohortVO update(Long id, CohortSaveRequest req) {
        SysCohort c = requireCohort(id);
        String name = req.getCohortName().trim();
        checkNameUnique(name, id);
        c.setCohortName(name);
        c.setGrade(trimToNull(req.getGrade()));
        c.setMajor(trimToNull(req.getMajor()));
        c.setCollege(trimToNull(req.getCollege()));
        c.setRemark(trimToNull(req.getRemark()));
        c.setOperator(UserContext.require().getUsername());
        c.setUpdateTime(LocalDateTime.now());
        cohortMapper.updateById(c);
        return toVO(c, countStudents(List.of(id)).getOrDefault(id, 0));
    }

    @Transactional(rollbackFor = Exception.class)
    public void delete(Long id) {
        requireCohort(id);
        int n = countStudents(List.of(id)).getOrDefault(id, 0);
        if (n > 0) {
            throw BizException.of("该行政班下还有学生，不能删除");
        }
        cohortMapper.deleteById(id);
    }

    public List<StudentVO> students(Long cohortId) {
        requireCohort(cohortId);
        List<SysUser> users = userMapper.selectList(new LambdaQueryWrapper<SysUser>()
                .eq(SysUser::getCohortId, cohortId)
                .orderByAsc(SysUser::getId));
        return toStudentVOs(users, Map.of(cohortId, requireCohort(cohortId).getCohortName()));
    }

    // ---------------- 学生分班 ----------------

    public PageResult<StudentVO> studentPage(long pageNum, long pageSize, String keyword, Long cohortId) {
        long current = Math.max(1, pageNum);
        long size = pageSize < 1 ? 10 : Math.min(pageSize, 100);
        Set<Long> studentIds = new HashSet<>(cohortMapper.selectUserIdsByRole(ROLE_STUDENT));
        List<StudentVO> rows = new ArrayList<>();
        if (studentIds.isEmpty()) {
            return PageResult.of(0, List.of(), current, size);
        }
        LambdaQueryWrapper<SysUser> qw = new LambdaQueryWrapper<SysUser>().in(SysUser::getId, studentIds);
        if (cohortId != null) {
            if (cohortId == 0L) {
                qw.isNull(SysUser::getCohortId);
            } else {
                qw.eq(SysUser::getCohortId, cohortId);
            }
        }
        if (keyword != null && !keyword.isBlank()) {
            String kw = keyword.trim();
            List<Long> idHits = userAuthMapper.selectList(new LambdaQueryWrapper<SysUserAuth>()
                    .like(SysUserAuth::getIdentifier, kw)).stream().map(SysUserAuth::getUserId).toList();
            qw.and(w -> {
                w.like(SysUser::getName, kw).or().like(SysUser::getPhone, kw).or().like(SysUser::getEmail, kw);
                if (!idHits.isEmpty()) { w.or().in(SysUser::getId, idHits); }
            });
        }
        qw.orderByAsc(SysUser::getId);
        List<SysUser> users = userMapper.selectList(qw);
        Map<Long, String> cohortNames = cohortNameMap();
        rows = toStudentVOs(users, cohortNames);
        long total = rows.size();
        int from = (int) Math.min((long) total, (current - 1) * size);
        int to = (int) Math.min(total, from + size);
        return PageResult.of(total, from >= to ? List.of() : rows.subList(from, to), current, size);
    }

    public List<UserBriefVO> teachers() {
        List<Long> ids = cohortMapper.selectUserIdsByRole(ROLE_TEACHER);
        if (ids.isEmpty()) {
            return List.of();
        }
        List<SysUser> users = userMapper.selectList(new LambdaQueryWrapper<SysUser>()
                .in(SysUser::getId, ids)
                .orderByAsc(SysUser::getId));
        Map<Long, String> identifiers = new HashMap<>();
        for (SysUserAuth a : userAuthMapper.selectList(new LambdaQueryWrapper<SysUserAuth>().eq(SysUserAuth::getIdentityType, 1))) {
            if (a.getUserId() != null) { identifiers.put(a.getUserId(), a.getIdentifier()); }
        }
        List<UserBriefVO> out = new ArrayList<>();
        for (SysUser u : users) {
            UserBriefVO v = new UserBriefVO();
            v.setUserId(u.getId());
            v.setName(u.getName());
            v.setIdentifier(identifiers.get(u.getId()));
            v.setCollege(u.getCollege());
            out.add(v);
        }
        return out;
    }

    @Transactional(rollbackFor = Exception.class)
    public void assign(AssignCohortRequest req) {
        if (req == null || req.getUserId() == null) {
            throw BizException.badRequest("缺少用户 id");
        }
        SysUser user = userMapper.selectById(req.getUserId());
        if (user == null || !cohortMapper.selectUserIdsByRole(ROLE_STUDENT).contains(user.getId())) {
            throw BizException.of("学生不存在");
        }
        Long cohortId = req.getCohortId() == null || req.getCohortId() <= 0 ? null : req.getCohortId();
        if (cohortId != null) {
            requireCohort(cohortId);
        }
        userMapper.update(null, new LambdaUpdateWrapper<SysUser>()
                .eq(SysUser::getId, user.getId())
                .set(SysUser::getCohortId, cohortId)
                .set(SysUser::getUpdateTime, LocalDateTime.now()));
    }

    // ---------------- 内部接口（供 kxm-course 等 Feign 调用） ----------------

    public InnerCohortVO innerGet(Long id) {
        SysCohort c = cohortMapper.selectById(id);
        if (c == null) {
            return null;
        }
        InnerCohortVO v = new InnerCohortVO();
        v.setId(c.getId());
        v.setCohortName(c.getCohortName());
        v.setGrade(c.getGrade());
        v.setMajor(c.getMajor());
        v.setCollege(c.getCollege());
        return v;
    }

    public InnerUserInfoVO innerUserInfo(Long userId) {
        SysUser u = userMapper.selectById(userId);
        if (u == null) {
            return null;
        }
        InnerUserInfoVO v = new InnerUserInfoVO();
        v.setId(u.getId());
        v.setName(u.getName());
        List<String> roles = new ArrayList<>();
        if (cohortMapper.selectUserIdsByRole("role_admin").contains(u.getId())) {
            roles.add("role_admin");
        }
        if (cohortMapper.selectUserIdsByRole(ROLE_TEACHER).contains(u.getId())) {
            roles.add(ROLE_TEACHER);
        }
        if (cohortMapper.selectUserIdsByRole(ROLE_STUDENT).contains(u.getId())) {
            roles.add(ROLE_STUDENT);
        }
        v.setRoles(roles);
        v.setCollege(u.getCollege());
        SysUserAuth auth = userAuthMapper.selectOne(new LambdaQueryWrapper<SysUserAuth>()
                .eq(SysUserAuth::getUserId, u.getId()).eq(SysUserAuth::getIdentityType, 1).last("limit 1"));
        v.setIdentifier(auth == null ? null : auth.getIdentifier());
        v.setCohortId(u.getCohortId());
        if (u.getCohortId() != null) {
            SysCohort c = cohortMapper.selectById(u.getCohortId());
            v.setCohortName(c == null ? null : c.getCohortName());
        }
        return v;
    }

    public List<InnerCohortVO> innerList() {
        List<InnerCohortVO> out = new ArrayList<>();
        for (SysCohort c : cohortMapper.selectList(null)) {
            InnerCohortVO v = new InnerCohortVO();
            v.setId(c.getId());
            v.setCohortName(c.getCohortName());
            v.setGrade(c.getGrade());
            v.setMajor(c.getMajor());
            v.setCollege(c.getCollege());
            out.add(v);
        }
        return out;
    }

    public List<Long> innerStudentIds(Long cohortId) {
        Set<Long> studentIds = new HashSet<>(cohortMapper.selectUserIdsByRole(ROLE_STUDENT));
        List<SysUser> users = userMapper.selectList(new LambdaQueryWrapper<SysUser>().eq(SysUser::getCohortId, cohortId));
        List<Long> out = new ArrayList<>();
        for (SysUser u : users) {
            if (studentIds.contains(u.getId())) {
                out.add(u.getId());
            }
        }
        return out;
    }

    // ---------------- helpers ----------------

    private List<SysCohort> queryAll(String keyword) {
        LambdaQueryWrapper<SysCohort> qw = new LambdaQueryWrapper<>();
        if (keyword != null && !keyword.isBlank()) {
            String kw = keyword.trim();
            qw.and(w -> w.like(SysCohort::getCohortName, kw).or().like(SysCohort::getGrade, kw).or().like(SysCohort::getMajor, kw));
        }
        qw.orderByDesc(SysCohort::getId);
        return cohortMapper.selectList(qw);
    }

    private void checkNameUnique(String name, Long excludeId) {
        LambdaQueryWrapper<SysCohort> qw = new LambdaQueryWrapper<SysCohort>().eq(SysCohort::getCohortName, name);
        if (excludeId != null) {
            qw.ne(SysCohort::getId, excludeId);
        }
        if (cohortMapper.selectCount(qw) > 0) {
            throw BizException.of("行政班名称已存在");
        }
    }

    private SysCohort requireCohort(Long id) {
        SysCohort c = id == null ? null : cohortMapper.selectById(id);
        if (c == null) {
            throw BizException.of("行政班不存在");
        }
        return c;
    }

    private Map<Long, Integer> countStudents(List<Long> cohortIds) {
        Map<Long, Integer> out = new HashMap<>();
        if (cohortIds == null || cohortIds.isEmpty()) {
            return out;
        }
        Set<Long> studentIds = new HashSet<>(cohortMapper.selectUserIdsByRole(ROLE_STUDENT));
        List<SysUser> users = userMapper.selectList(new LambdaQueryWrapper<SysUser>()
                .in(SysUser::getCohortId, cohortIds)
                .isNotNull(SysUser::getCohortId));
        for (SysUser u : users) {
            if (studentIds.contains(u.getId())) {
                out.merge(u.getCohortId(), 1, Integer::sum);
            }
        }
        return out;
    }

    private Map<Long, String> cohortNameMap() {
        Map<Long, String> m = new HashMap<>();
        for (SysCohort c : cohortMapper.selectList(null)) {
            m.put(c.getId(), c.getCohortName());
        }
        return m;
    }

    private List<StudentVO> toStudentVOs(List<SysUser> users, Map<Long, String> cohortNames) {
        Map<Long, String> identifiers = new HashMap<>();
        for (SysUserAuth a : userAuthMapper.selectList(new LambdaQueryWrapper<SysUserAuth>().eq(SysUserAuth::getIdentityType, 1))) {
            if (a.getUserId() != null) { identifiers.put(a.getUserId(), a.getIdentifier()); }
        }
        Map<Long, SysCohort> cohorts = new HashMap<>();
        for (SysCohort c : cohortMapper.selectList(null)) { cohorts.put(c.getId(), c); }
        List<StudentVO> out = new ArrayList<>();
        for (SysUser u : users) {
            StudentVO v = new StudentVO();
            v.setUserId(u.getId());
            v.setIdentifier(identifiers.get(u.getId()));
            v.setName(u.getName());
            v.setPhone(u.getPhone());
            v.setEmail(u.getEmail());
            v.setStatus(u.getStatus());
            v.setCohortId(u.getCohortId());
            if (u.getCohortId() != null) {
                v.setCohortName(cohortNames.get(u.getCohortId()));
                SysCohort c = cohorts.get(u.getCohortId());
                if (c != null) { v.setGrade(c.getGrade()); v.setMajor(c.getMajor()); v.setCollege(c.getCollege()); }
            }
            out.add(v);
        }
        return out;
    }

    private CohortVO toVO(SysCohort c, int studentCount) {
        CohortVO v = new CohortVO();
        v.setId(c.getId());
        v.setCohortName(c.getCohortName());
        v.setGrade(c.getGrade());
        v.setMajor(c.getMajor());
        v.setCollege(c.getCollege());
        v.setRemark(c.getRemark());
        v.setStatus(c.getStatus());
        v.setStudentCount(studentCount);
        v.setCreateTime(c.getCreateTime());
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