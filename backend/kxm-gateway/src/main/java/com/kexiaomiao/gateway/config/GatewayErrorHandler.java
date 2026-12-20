package com.kexiaomiao.gateway.config;

import org.springframework.boot.web.reactive.error.ErrorWebExceptionHandler;
import org.springframework.core.annotation.Order;
import org.springframework.http.HttpStatusCode;
import org.springframework.http.MediaType;
import org.springframework.http.server.reactive.ServerHttpResponse;
import org.springframework.stereotype.Component;
import org.springframework.web.server.ResponseStatusException;
import org.springframework.web.server.ServerWebExchange;
import reactor.core.publisher.Mono;

import java.nio.charset.StandardCharsets;

/**
 * 网关兜底异常处理：下游服务不可达（连接拒绝/超时）时，不再返回 Spring 默认的
 * {timestamp,path,status,error} 错误体，统一成与业务一致的 {code,msg,data}。
 * <ul>
 *   <li>AI 服务（/api/ai/**）不可用 → HTTP 503, code=503, msg=AI 服务暂不可用，请稍后重试</li>
 *   <li>其他下游不可用 → HTTP 503, code=503, msg=服务暂不可用，请稍后重试</li>
 *   <li>无路由 404 → HTTP 404, code=404, msg=接口不存在</li>
 * </ul>
 */
@Component
@Order(-2)
public class GatewayErrorHandler implements ErrorWebExceptionHandler {

    @Override
    public Mono<Void> handle(ServerWebExchange exchange, Throwable ex) {
        ServerHttpResponse response = exchange.getResponse();
        if (response.isCommitted()) {
            return Mono.error(ex);
        }
        String path = exchange.getRequest().getURI().getPath();
        HttpStatusCode status = response.getStatusCode();
        if (ex instanceof ResponseStatusException rse) {
            status = rse.getStatusCode();
        }

        int code;
        String msg;
        if (status != null && status.value() == 404) {
            code = 404;
            msg = "接口不存在";
        } else if (status != null && status.is4xxClientError()) {
            code = status.value();
            msg = "请求无效";
        } else {
            code = 503;
            msg = path.startsWith("/api/ai/") ? "AI 服务暂不可用，请稍后重试" : "服务暂不可用，请稍后重试";
        }

        response.setStatusCode(HttpStatusCode.valueOf(code));
        response.getHeaders().setContentType(MediaType.APPLICATION_JSON);
        byte[] bytes = ("{\"code\":" + code + ",\"msg\":\"" + msg + "\",\"data\":null}")
                .getBytes(StandardCharsets.UTF_8);
        return response.writeWith(Mono.just(response.bufferFactory().wrap(bytes)));
    }
}