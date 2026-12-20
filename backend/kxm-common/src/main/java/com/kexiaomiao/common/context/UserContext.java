package com.kexiaomiao.common.context;

import com.kexiaomiao.common.exception.BizException;
import com.kexiaomiao.common.security.LoginUser;

/**
 * 当前登录用户上下文。只信网关注入的请求头，绝不读前端传的 userId。
 */
public final class UserContext {

    private static final ThreadLocal<LoginUser> HOLDER = new ThreadLocal<>();

    private UserContext() {
    }

    public static void set(LoginUser user) {
        HOLDER.set(user);
    }

    public static LoginUser get() {
        return HOLDER.get();
    }

    public static LoginUser require() {
        LoginUser user = HOLDER.get();
        if (user == null || user.getUserId() == null) {
            throw BizException.unauthorized("未获取到登录信息，请重新登录");
        }
        return user;
    }

    public static Long userId() {
        return require().getUserId();
    }

    public static String tenant() {
        LoginUser u = require();
        return u.getTenantCode() == null ? "" : u.getTenantCode();
    }

    public static void clear() {
        HOLDER.remove();
    }
}