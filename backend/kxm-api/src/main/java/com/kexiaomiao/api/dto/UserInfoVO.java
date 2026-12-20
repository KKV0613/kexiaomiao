package com.kexiaomiao.api.dto;

import lombok.Builder;
import lombok.Data;

import java.util.List;

@Data
@Builder
public class UserInfoVO {

    private Long id;
    private String username;
    private String name;
    private String email;
    private String phone;
    private Integer status;
    private String tenantCode;
    private Long deptId;
    /** 角色编码，如 role_admin / role_teacher / role_student，前端据此渲染菜单与按钮 */
    private List<String> roles;

    // ===== R1.5 学籍展示（仅 /system/user/me 填充；学生未分班或非学生时为空） =====
    /** 所属行政班 id */
    private Long cohortId;
    /** 行政班名称，如「23级软件技术3班」 */
    private String cohortName;
    /** 年级，如「23级」 */
    private String grade;
    /** 专业，如「软件技术」 */
    private String major;
    /** 学院，如「计算机学院」 */
    private String college;
}