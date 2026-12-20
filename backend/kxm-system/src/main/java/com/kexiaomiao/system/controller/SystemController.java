package com.kexiaomiao.system.controller;

import com.kexiaomiao.api.dto.MenuVO;
import com.kexiaomiao.api.dto.UserInfoVO;
import com.kexiaomiao.common.annotation.RequireRoles;
import com.kexiaomiao.common.context.UserContext;
import com.kexiaomiao.common.exception.BizException;
import com.kexiaomiao.common.web.Result;
import com.kexiaomiao.system.entity.SysCohort;
import com.kexiaomiao.system.entity.SysRole;
import com.kexiaomiao.system.entity.SysUser;
import com.kexiaomiao.system.mapper.SysCohortMapper;
import com.kexiaomiao.system.mapper.SysRoleMapper;
import com.kexiaomiao.system.mapper.SysUserMapper;
import com.kexiaomiao.system.service.MenuService;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;

@RestController
@RequestMapping("/system")
@RequiredArgsConstructor
public class SystemController {

    private final SysUserMapper userMapper;
    private final SysRoleMapper roleMapper;
    private final SysCohortMapper cohortMapper;
    private final MenuService menuService;

    @GetMapping("/user/me")
    public Result<UserInfoVO> me() {
        SysUser user = userMapper.selectById(UserContext.userId());
        if (user == null) {
            throw BizException.unauthorized("账号不存在或已失效，请重新登录");
        }
        UserInfoVO.UserInfoVOBuilder vb = UserInfoVO.builder()
                .id(user.getId())
                .name(user.getName())
                .email(user.getEmail())
                .phone(user.getPhone())
                .status(user.getStatus())
                .tenantCode(user.getTenantCode())
                .deptId(user.getDeptId())
                .roles(com.kexiaomiao.common.context.UserContext.require().getRoles());
        if (user.getCollege() != null) {
            vb.college(user.getCollege());
        }
        // R1.5 学籍展示：学生带出所属行政班的年级/专业/学院/班名（未分班时为空）
        if (user.getCohortId() != null) {
            SysCohort cohort = cohortMapper.selectById(user.getCohortId());
            if (cohort != null) {
                vb.cohortId(cohort.getId())
                        .cohortName(cohort.getCohortName())
                        .grade(cohort.getGrade())
                        .major(cohort.getMajor())
                        .college(cohort.getCollege());
            }
        }
        return Result.ok(vb.build());
    }

    @GetMapping("/menu/routes")
    public Result<List<MenuVO>> routes() {
        return Result.ok(menuService.routesOf(UserContext.userId()));
    }

    /** 按 id 取用户简要信息：成绩管理里把 userId 显示成姓名（仅管理员/教师可查） */
    @GetMapping("/user/{id}")
    @RequireRoles({"role_admin", "role_teacher"})
    public Result<UserInfoVO> byId(@PathVariable Long id) {
        SysUser user = userMapper.selectById(id);
        if (user == null) {
            return Result.ok(null);
        }
        return Result.ok(UserInfoVO.builder()
                .id(user.getId())
                .name(user.getName())
                .phone(user.getPhone())
                .build());
    }

    @GetMapping("/role/list")
    @RequireRoles({"role_admin"})
    public Result<List<SysRole>> roles() {
        return Result.ok(roleMapper.selectList(null));
    }
}