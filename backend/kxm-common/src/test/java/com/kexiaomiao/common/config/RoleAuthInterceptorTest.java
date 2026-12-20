package com.kexiaomiao.common.config;

import com.kexiaomiao.common.annotation.RequireRoles;
import com.kexiaomiao.common.context.UserContext;
import com.kexiaomiao.common.exception.BizException;
import com.kexiaomiao.common.security.LoginUser;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.mock.web.MockHttpServletRequest;
import org.springframework.mock.web.MockHttpServletResponse;
import org.springframework.web.method.HandlerMethod;

import java.util.List;

import static org.junit.jupiter.api.Assertions.*;

/**
 * P1-5 纯逻辑单测：@RequireRoles 权限拦截器。
 * 覆盖类级/方法级注解优先级、角色交集、未登录/无角色/空注解/非 HandlerMethod 放行。
 */
class RoleAuthInterceptorTest {

    private final RoleAuthInterceptor interceptor = new RoleAuthInterceptor();
    private final MockHttpServletRequest req = new MockHttpServletRequest();
    private final MockHttpServletResponse resp = new MockHttpServletResponse();

    @RequireRoles({"role_admin", "role_teacher"})
    static class ClassAnnotated {
        public void classRule() {
        }

        @RequireRoles({"role_admin"})
        public void strictAdminOnly() {
        }

        @RequireRoles({})
        public void emptyMethodRule() {
        }
    }

    static class NoAnnotation {
        public void open() {
        }
    }

    private HandlerMethod handler(Object bean, String methodName) throws Exception {
        return new HandlerMethod(bean, bean.getClass().getMethod(methodName));
    }

    private void login(Long userId, List<String> roles) {
        UserContext.set(LoginUser.builder().userId(userId).username("u").roles(roles).build());
    }

    @AfterEach
    void clear() {
        UserContext.clear();
    }

    @Test
    @DisplayName("非 HandlerMethod（静态资源等）与未标注接口直接放行，即使未登录")
    void passThroughWhenNotHandlerOrNoAnnotation() throws Exception {
        assertTrue(interceptor.preHandle(req, resp, "not-a-handler"));
        assertTrue(interceptor.preHandle(req, resp, handler(new NoAnnotation(), "open")));
    }

    @Test
    @DisplayName("有 @RequireRoles 但未登录（UserContext 为空）→ 401")
    void unauthorizedWhenNoLogin() throws Exception {
        BizException e = assertThrows(BizException.class,
                () -> interceptor.preHandle(req, resp, handler(new ClassAnnotated(), "classRule")));
        assertEquals(401, e.getCode());
        assertTrue(e.getMessage().contains("未登录"));
    }

    @Test
    @DisplayName("UserContext 有 user 但无 userId 也按未登录处理")
    void unauthorizedWhenUserIdNull() throws Exception {
        login(null, List.of("role_admin"));
        BizException e = assertThrows(BizException.class,
                () -> interceptor.preHandle(req, resp, handler(new ClassAnnotated(), "classRule")));
        assertEquals(401, e.getCode());
    }

    @Test
    @DisplayName("角色列表含注解中任一角色即放行（class 级 admin/teacher 允许）")
    void roleIntersectionPasses() throws Exception {
        login(1L, List.of("role_admin"));
        assertTrue(interceptor.preHandle(req, resp, handler(new ClassAnnotated(), "classRule")));
        login(4L, List.of("role_teacher"));
        assertTrue(interceptor.preHandle(req, resp, handler(new ClassAnnotated(), "classRule")));
    }

    @Test
    @DisplayName("角色不匹配（student / 空角色 / null 角色）→ 403 且提示所需角色")
    void forbiddenWhenRoleNotAllowed() throws Exception {
        login(5L, List.of("role_student"));
        BizException e = assertThrows(BizException.class,
                () -> interceptor.preHandle(req, resp, handler(new ClassAnnotated(), "classRule")));
        assertEquals(403, e.getCode());
        assertTrue(e.getMessage().contains("role_admin/role_teacher"), e.getMessage());

        login(5L, List.of());
        BizException e2 = assertThrows(BizException.class,
                () -> interceptor.preHandle(req, resp, handler(new ClassAnnotated(), "classRule")));
        assertEquals(403, e2.getCode());

        login(5L, null);
        BizException e3 = assertThrows(BizException.class,
                () -> interceptor.preHandle(req, resp, handler(new ClassAnnotated(), "classRule")));
        assertEquals(403, e3.getCode());
    }

    @Test
    @DisplayName("方法级注解优先于类级：teacher 可访问类级规则，但访问方法级仅 admin 的接口被 403")
    void methodAnnotationOverridesClass() throws Exception {
        login(4L, List.of("role_teacher"));
        assertTrue(interceptor.preHandle(req, resp, handler(new ClassAnnotated(), "classRule")));
        BizException e = assertThrows(BizException.class,
                () -> interceptor.preHandle(req, resp, handler(new ClassAnnotated(), "strictAdminOnly")));
        assertEquals(403, e.getCode());
        assertTrue(e.getMessage().contains("role_admin"), e.getMessage());

        login(1L, List.of("role_admin"));
        assertTrue(interceptor.preHandle(req, resp, handler(new ClassAnnotated(), "strictAdminOnly")));
    }

    @Test
    @DisplayName("空角色注解 @RequireRoles({}) 不匹配任何人 → 403")
    void emptyRequiredRolesForbidsEveryone() throws Exception {
        login(1L, List.of("role_admin"));
        BizException e = assertThrows(BizException.class,
                () -> interceptor.preHandle(req, resp, handler(new ClassAnnotated(), "emptyMethodRule")));
        assertEquals(403, e.getCode());
    }
}