package com.kexiaomiao.common.annotation;

import java.lang.annotation.ElementType;
import java.lang.annotation.Retention;
import java.lang.annotation.RetentionPolicy;
import java.lang.annotation.Target;

/**
 * 接口级角色校验：标注在 Controller 类或方法上，命中任一角色即放行。
 *
 * 分工约定（与菜单权限配套，菜单管"看不看得见"，这里管"调不调得动"）：
 * - role_admin   超级管理员：全部
 * - role_teacher 教师：题库维护、组卷发布、查看全部成绩
 * - role_student 学生：参加考试、只读自己的成绩
 *
 * 为什么不用 Spring Security 的 @PreAuthorize：
 * 当前链路的身份是网关解析 JWT 后用 X-User-* 头透传的，没有 SecurityContext；
 * 引入 Security 6 需要每个服务都配一遍资源服务器，改造成本高。
 * 这里用拦截器读 UserContext，语义等价、边界清晰，后续接 Security 时只换实现不改注解。
 */
@Target({ElementType.TYPE, ElementType.METHOD})
@Retention(RetentionPolicy.RUNTIME)
public @interface RequireRoles {

    /** 允许的角色 code，命中任意一个即可 */
    String[] value();
}