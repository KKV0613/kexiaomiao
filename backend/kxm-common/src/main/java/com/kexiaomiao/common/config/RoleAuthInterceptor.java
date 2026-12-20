package com.kexiaomiao.common.config;

import com.kexiaomiao.common.annotation.RequireRoles;
import com.kexiaomiao.common.context.UserContext;
import com.kexiaomiao.common.exception.BizException;
import com.kexiaomiao.common.security.LoginUser;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import org.springframework.core.annotation.AnnotatedElementUtils;
import org.springframework.lang.NonNull;
import org.springframework.web.method.HandlerMethod;
import org.springframework.web.servlet.HandlerInterceptor;

import java.util.Arrays;
import java.util.List;

/**
 * 读 {@link RequireRoles}，按 UserContext 里的角色列表做交集判断。
 * 方法上的注解优先于类上的注解（方法级可以比类级更严）。
 */
public class RoleAuthInterceptor implements HandlerInterceptor {

    @Override
    public boolean preHandle(@NonNull HttpServletRequest request,
                             @NonNull HttpServletResponse response,
                             @NonNull Object handler) {
        if (!(handler instanceof HandlerMethod method)) {
            return true;
        }
        RequireRoles required = AnnotatedElementUtils.findMergedAnnotation(method.getMethod(), RequireRoles.class);
        if (required == null) {
            required = AnnotatedElementUtils.findMergedAnnotation(method.getBeanType(), RequireRoles.class);
        }
        if (required == null) {
            return true;
        }

        LoginUser user = UserContext.get();
        if (user == null || user.getUserId() == null) {
            throw BizException.unauthorized("未登录，无法访问该接口");
        }
        List<String> allowed = Arrays.asList(required.value());
        List<String> mine = user.getRoles() == null ? List.of() : user.getRoles();
        boolean pass = mine.stream().anyMatch(allowed::contains);
        if (!pass) {
            throw BizException.forbidden("当前角色无权访问该接口（需要：" + String.join("/", allowed) + "）");
        }
        return true;
    }
}