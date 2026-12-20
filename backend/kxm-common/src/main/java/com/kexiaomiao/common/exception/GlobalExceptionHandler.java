package com.kexiaomiao.common.exception;

import com.kexiaomiao.common.web.Result;
import com.kexiaomiao.common.web.ResultCode;
import jakarta.validation.ConstraintViolationException;
import lombok.extern.slf4j.Slf4j;
import org.springframework.dao.DataAccessException;
import org.springframework.http.converter.HttpMessageNotReadableException;
import org.springframework.validation.BindException;
import org.springframework.validation.FieldError;
import org.springframework.web.HttpMediaTypeNotSupportedException;
import org.springframework.web.HttpRequestMethodNotSupportedException;
import org.springframework.web.bind.MethodArgumentNotValidException;
import org.springframework.web.bind.MissingRequestHeaderException;
import org.springframework.web.bind.MissingServletRequestParameterException;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;
import org.springframework.web.method.annotation.MethodArgumentTypeMismatchException;
import org.springframework.web.multipart.MaxUploadSizeExceededException;
import org.springframework.web.multipart.support.MissingServletRequestPartException;
import org.springframework.web.servlet.resource.NoResourceFoundException;

import java.util.stream.Collectors;

/**
 * 全局异常处理器（所有业务服务共用；网关有自己的 WebFlux 写法）。
 * 统一约定：HTTP 200 + Result{code,msg,data}，code 语义见 {@link ResultCode}。
 * 原则：能归类的都给准确 code；没归类的走兜底 500，只给通用文案，细节只进日志。
 */
@Slf4j
@RestControllerAdvice
public class GlobalExceptionHandler {

    /** 业务异常：code/msg 由 BizException 决定 */
    @ExceptionHandler(BizException.class)
    public Result<Void> handleBiz(BizException e) {
        log.warn("业务异常[{}]: {}", e.getCode(), e.getMessage());
        return Result.fail(e.getCode(), e.getMessage());
    }

    @ExceptionHandler({MethodArgumentNotValidException.class, BindException.class})
    public Result<Void> handleValid(BindException e) {
        String msg = e.getBindingResult().getFieldErrors().stream()
                .map(FieldError::getDefaultMessage)
                .collect(Collectors.joining("; "));
        return Result.fail(ResultCode.PARAM_ERROR.getCode(), msg);
    }

    /** 方法参数上的 @NotBlank/@Min 等约束（如 @RequestParam @Min(1)） */
    @ExceptionHandler(ConstraintViolationException.class)
    public Result<Void> handleConstraint(ConstraintViolationException e) {
        String msg = e.getConstraintViolations().stream()
                .map(v -> v.getMessage())
                .collect(Collectors.joining("; "));
        log.warn("参数约束校验失败: {}", msg);
        return Result.fail(ResultCode.PARAM_ERROR.getCode(), msg.isEmpty() ? "参数错误" : msg);
    }

    /** 请求体缺失或 JSON 格式错：属于参数问题，不能报 500 */
    @ExceptionHandler(HttpMessageNotReadableException.class)
    public Result<Void> handleUnreadable(HttpMessageNotReadableException e) {
        log.warn("请求体解析失败: {}", e.getMessage());
        return Result.fail(ResultCode.PARAM_ERROR.getCode(), "请求体缺失或 JSON 格式错误");
    }

    /** 缺少必填查询参数 / 请求头，或路径、查询参数类型不对（如 id=abc）：400 */
    @ExceptionHandler({
            MissingServletRequestParameterException.class,
            MissingRequestHeaderException.class,
            MethodArgumentTypeMismatchException.class
    })
    public Result<Void> handleBadParam(Exception e) {
        log.warn("请求参数错误: {}", e.getMessage());
        return Result.fail(ResultCode.PARAM_ERROR.getCode(), "请求参数错误");
    }

    /** 请求方法不对（如 GET 调 POST 接口）：405 */
    @ExceptionHandler(HttpRequestMethodNotSupportedException.class)
    public Result<Void> handleMethodNotSupported(HttpRequestMethodNotSupportedException e) {
        log.warn("请求方法不支持: {}", e.getMessage());
        return Result.fail(ResultCode.METHOD_NOT_ALLOWED.getCode(), "请求方法不支持：" + e.getMethod());
    }

    /** Content-Type 不对（如表单/text 调 JSON 接口）：415 */
    @ExceptionHandler(HttpMediaTypeNotSupportedException.class)
    public Result<Void> handleMediaType(HttpMediaTypeNotSupportedException e) {
        log.warn("Content-Type 不支持: {}", e.getMessage());
        return Result.fail(ResultCode.UNSUPPORTED_MEDIA_TYPE.getCode(),
                "不支持的 Content-Type：" + e.getContentType());
    }

    /** 上传缺文件字段（multipart 里没有 file 部分）：400，不能报 500 */
    @ExceptionHandler(MissingServletRequestPartException.class)
    public Result<Void> handleMissingPart(MissingServletRequestPartException e) {
        log.warn("缺少 multipart 字段: {}", e.getRequestPartName());
        return Result.fail(ResultCode.PARAM_ERROR.getCode(), "缺少上传文件（字段名 " + e.getRequestPartName() + "）");
    }

    /** 上传超过 multipart 上限：Tomcat 在进 Controller 前就抛，必须在这里转成 400（否则是 500） */
    @ExceptionHandler(MaxUploadSizeExceededException.class)
    public Result<Void> handleUploadSize(MaxUploadSizeExceededException e) {
        log.warn("上传文件超过大小上限: {}", e.getMessage());
        return Result.fail(ResultCode.PARAM_ERROR.getCode(), "上传文件超过大小上限");
    }

    /** 路径不存在：Spring 6 抛 NoResourceFoundException（静态资源兜底）。不能报 500 */
    @ExceptionHandler(NoResourceFoundException.class)
    public Result<Void> handleNoResource(NoResourceFoundException e) {
        log.warn("接口不存在: {} {}", e.getHttpMethod(), e.getResourcePath());
        return Result.fail(ResultCode.NOT_FOUND.getCode(), "接口不存在：" + e.getResourcePath());
    }

    /** 数据库访问异常（连接断开/超时/SQL 错）：不外泄 SQL，统一 500 通用文案 */
    @ExceptionHandler(DataAccessException.class)
    public Result<Void> handleDataAccess(DataAccessException e) {
        log.error("数据库访问异常", e);
        return Result.fail(ResultCode.ERROR.getCode(), "数据服务暂不可用，请稍后重试");
    }

    /** 兜底：未预期异常只给通用文案，堆栈进日志 */
    @ExceptionHandler(Exception.class)
    public Result<Void> handleOther(Exception e) {
        log.error("系统异常", e);
        return Result.fail(ResultCode.ERROR);
    }
}