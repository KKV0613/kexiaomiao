package com.kexiaomiao.common.web;

import lombok.Getter;

/**
 * 全局统一响应码。约定：
 * <ul>
 *   <li>2xx：成功</li>
 *   <li>4xx：客户端问题（参数错、未登录、无权限、不存在、方法/类型不支持）</li>
 *   <li>1000：业务规则失败（如"试卷不存在""已交卷"，msg 为具体原因；不再伪装成 500 服务器错误）</li>
 *   <li>503/500：服务端问题（依赖不可用 / 未预期异常）</li>
 * </ul>
 */
@Getter
public enum ResultCode {

    SUCCESS(200, "操作成功"),
    PARAM_ERROR(400, "参数错误"),
    UNAUTHORIZED(401, "未登录或登录已过期"),
    FORBIDDEN(403, "无权限访问"),
    NOT_FOUND(404, "资源不存在"),
    METHOD_NOT_ALLOWED(405, "请求方法不支持"),
    UNSUPPORTED_MEDIA_TYPE(415, "不支持的 Content-Type"),
    ERROR(500, "服务器内部错误"),
    SERVICE_UNAVAILABLE(503, "服务暂不可用，请稍后重试"),
    /** 业务规则失败：请求本身合法，但当前状态不允许（msg 带具体原因） */
    BIZ_ERROR(1000, "业务处理失败");

    private final int code;
    private final String msg;

    ResultCode(int code, String msg) {
        this.code = code;
        this.msg = msg;
    }
}