package com.kexiaomiao.common.web;

import com.kexiaomiao.common.exception.BizException;
import com.kexiaomiao.common.exception.GlobalExceptionHandler;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.http.converter.HttpMessageNotReadableException;

import static org.junit.jupiter.api.Assertions.*;

/**
 * P1-5 纯逻辑单测：统一响应体、业务异常语义工厂、全局异常处理器归类。
 */
class ResultAndExceptionTest {

    private final GlobalExceptionHandler handler = new GlobalExceptionHandler();

    @Test
    @DisplayName("Result.ok/fail/isSuccess 字段与成功码")
    void resultBasics() {
        Result<String> ok = Result.ok("data");
        assertEquals(200, ok.getCode());
        assertEquals("操作成功", ok.getMsg());
        assertEquals("data", ok.getData());
        assertTrue(ok.isSuccess());
        assertNotNull(ok.getTimestamp());

        Result<Void> fail = Result.fail(ResultCode.FORBIDDEN);
        assertEquals(403, fail.getCode());
        assertEquals("无权限访问", fail.getMsg());
        assertFalse(fail.isSuccess());
    }

    @Test
    @DisplayName("BizException 工厂方法 code 映射：1000/400/401/403/404/503")
    void bizExceptionFactories() {
        assertEquals(1000, BizException.of("业务失败").getCode());
        assertEquals("业务失败", BizException.of("业务失败").getMessage());
        assertEquals(400, BizException.badRequest("x").getCode());
        assertEquals(401, BizException.unauthorized("x").getCode());
        assertEquals(403, BizException.forbidden("x").getCode());
        assertEquals(404, BizException.notFound("x").getCode());
        assertEquals(503, BizException.serviceUnavailable("x").getCode());
        assertEquals(ResultCode.BIZ_ERROR.getCode(), new BizException(ResultCode.BIZ_ERROR).getCode());
    }

    @Test
    @DisplayName("GlobalExceptionHandler：业务异常转 HTTP 200 Result{code,msg} 原样返回")
    void handleBizException() {
        Result<Void> r = handler.handleBiz(BizException.of("题目不存在"));
        assertEquals(1000, r.getCode());
        assertEquals("题目不存在", r.getMsg());
        assertNull(r.getData());
    }

    @Test
    @DisplayName("GlobalExceptionHandler：请求体缺失/JSON 错 归类为 400，不报 500")
    void handleUnreadableBody() {
        Result<Void> r = handler.handleUnreadable(new HttpMessageNotReadableException("bad"));
        assertEquals(400, r.getCode());
        assertTrue(r.getMsg().contains("请求体"));
    }

    @Test
    @DisplayName("GlobalExceptionHandler：兜底未预期异常只给通用 500 文案，不外泄异常细节")
    void handleOtherHidesDetails() {
        Result<Void> r = handler.handleOther(new RuntimeException("jdbc:mysql://secret-password"));
        assertEquals(500, r.getCode());
        assertEquals("服务器内部错误", r.getMsg());
    }
}