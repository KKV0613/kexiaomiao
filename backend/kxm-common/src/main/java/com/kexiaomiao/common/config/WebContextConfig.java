package com.kexiaomiao.common.config;

import com.kexiaomiao.common.context.UserContext;
import com.kexiaomiao.common.context.UserHeaders;
import com.kexiaomiao.common.security.LoginUser;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import org.springframework.boot.autoconfigure.condition.ConditionalOnWebApplication;
import org.springframework.context.annotation.Configuration;
import org.springframework.lang.NonNull;
import org.springframework.web.servlet.HandlerInterceptor;
import org.springframework.web.servlet.config.annotation.InterceptorRegistry;
import org.springframework.web.servlet.config.annotation.WebMvcConfigurer;

import java.util.Arrays;
import java.util.List;

/**
 * 把网关透传的请求头还原成 LoginUser，放进 ThreadLocal。
 * 业务代码统一用 UserContext.get()，不接触 HttpServletRequest。
 */
@Configuration
@ConditionalOnWebApplication(type = ConditionalOnWebApplication.Type.SERVLET)
public class WebContextConfig implements WebMvcConfigurer {

    @Override
    public void addInterceptors(@NonNull InterceptorRegistry registry) {
        registry.addInterceptor(new HandlerInterceptor() {
            @Override
            public boolean preHandle(@NonNull HttpServletRequest request,
                                     @NonNull HttpServletResponse response,
                                     @NonNull Object handler) {
                String uid = request.getHeader(UserHeaders.USER_ID);
                if (uid != null && !uid.isBlank()) {
                    String roles = request.getHeader(UserHeaders.ROLES);
                    List<String> roleList = roles == null || roles.isBlank()
                            ? List.of()
                            : Arrays.stream(roles.split(",")).map(String::trim).filter(s -> !s.isEmpty()).toList();
                    UserContext.set(LoginUser.builder()
                            .userId(Long.parseLong(uid))
                            .username(request.getHeader(UserHeaders.USERNAME))
                            .name(request.getHeader(UserHeaders.NAME))
                            .tenantCode(request.getHeader(UserHeaders.TENANT))
                            .roles(roleList)
                            .build());
                }
                return true;
            }

            @Override
            public void afterCompletion(@NonNull HttpServletRequest request,
                                        @NonNull HttpServletResponse response,
                                        @NonNull Object handler, Exception ex) {
                UserContext.clear();
            }
        }).order(0);

        // 角色校验必须在 UserContext 还原之后执行
        registry.addInterceptor(new RoleAuthInterceptor()).order(1);
    }
}