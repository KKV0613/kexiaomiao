package com.kexiaomiao.common.exception;

import com.kexiaomiao.common.web.ResultCode;
import lombok.Getter;

/**
 * 统一业务异常：业务代码只抛它，由 {@link GlobalExceptionHandler} 统一转成 Result。
 * 需要特定响应码时用下面的语义工厂方法，不要在业务里写裸数字。
 */
@Getter
public class BizException extends RuntimeException {

    private final int code;

    public BizException(String msg) {
        this(ResultCode.BIZ_ERROR.getCode(), msg);
    }

    public BizException(int code, String msg) {
        super(msg);
        this.code = code;
    }

    public BizException(ResultCode rc) {
        this(rc.getCode(), rc.getMsg());
    }

    /** 业务规则失败（code=1000），msg 写具体原因 */
    public static BizException of(String msg) {
        return new BizException(ResultCode.BIZ_ERROR.getCode(), msg);
    }

    public static BizException of(ResultCode rc, String msg) {
        return new BizException(rc.getCode(), msg);
    }

    public static BizException badRequest(String msg) {
        return new BizException(ResultCode.PARAM_ERROR.getCode(), msg);
    }

    public static BizException unauthorized(String msg) {
        return new BizException(ResultCode.UNAUTHORIZED.getCode(), msg);
    }

    public static BizException forbidden(String msg) {
        return new BizException(ResultCode.FORBIDDEN.getCode(), msg);
    }

    public static BizException notFound(String msg) {
        return new BizException(ResultCode.NOT_FOUND.getCode(), msg);
    }

    public static BizException serviceUnavailable(String msg) {
        return new BizException(ResultCode.SERVICE_UNAVAILABLE.getCode(), msg);
    }
}