package com.kexiaomiao.gateway.filter;

import io.jsonwebtoken.Claims;
import io.jsonwebtoken.ExpiredJwtException;
import io.jsonwebtoken.Jwts;
import io.jsonwebtoken.security.Keys;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.cloud.gateway.filter.GatewayFilterChain;
import org.springframework.cloud.gateway.filter.GlobalFilter;
import org.springframework.core.Ordered;
import org.springframework.core.io.buffer.DataBuffer;
import org.springframework.data.redis.core.ReactiveStringRedisTemplate;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpMethod;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.server.reactive.ServerHttpRequest;
import org.springframework.http.server.reactive.ServerHttpResponse;
import org.springframework.stereotype.Component;
import org.springframework.util.AntPathMatcher;
import org.springframework.web.server.ServerWebExchange;
import reactor.core.publisher.Mono;

import javax.crypto.SecretKey;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.HexFormat;
import java.util.List;
import java.util.stream.Collectors;

/**
 * 网关统一鉴权：
 * 1. 白名单直接放行；
 * 2. 校验 JWT（区分"过期"与"无效"），把用户信息写进请求头透传给下游；
 * 3. 强制移除客户端自带的 X-User-* 头，防止伪造身份（越权第一道闸）；
 * 4. 查 Redis 登出黑名单（kxm:token:blacklist:{jti}），登出后 token 立即失效；
 *    Redis 不可用时降级为放行（fail-open）并打 WARN，不阻断业务。
 */
@Slf4j
@Component
@RequiredArgsConstructor
public class JwtAuthGlobalFilter implements GlobalFilter, Ordered {

    public static final String BLACKLIST_PREFIX = "kxm:token:blacklist:";

    private static final AntPathMatcher MATCHER = new AntPathMatcher();

    private static final List<String> WHITELIST = List.of(
            "/api/auth/login",
            "/api/auth/captcha",
            "/api/auth/register",
            "/actuator/**",
            "/api/ai/health"
    );

    /**
     * 公开浏览白名单（A1/F8，仅 GET）：任务书要求「未登录用户可浏览课程广场、课程简介、教师信息」。
     * 只放行未带令牌的 GET；带了令牌仍走正常鉴权解析身份（教师看自己的未上架课程靠它）。
     * 未上架课程是否可见由 kxm-course 的 CourseService.requireVisible 判定，网关不做业务判断。
     */
    private static final List<String> PUBLIC_GET = List.of(
            "/api/course/page",
            "/api/course/categories",
            "/api/course/*",
            "/api/course/*/chapters"
    );

    private final ReactiveStringRedisTemplate redisTemplate;

    @Value("${kxm.jwt.secret}")
    private String secret;

    @Override
    public Mono<Void> filter(ServerWebExchange exchange, GatewayFilterChain chain) {
        ServerHttpRequest request = exchange.getRequest();
        String path = request.getURI().getPath();

        // 路径守卫：网关统一拒绝 .. / 编码分隔符 / 分号 / 双斜杠 等可疑原始路径，
        // 防止经由某条路由前缀穿越到内网接口（如 /api/exam/subject/../inner/exam/1）
        String rawPath = request.getURI().getRawPath();
        if (rawPath != null  && isSuspiciousPath(rawPath)) {
            log.warn("拦截可疑路径: {} {}", request.getMethod(), rawPath);
            return badRequest(exchange, "非法的请求路径");
        }

        // 跨域预检直接放行
        if (HttpMethod.OPTIONS.equals(request.getMethod())) {
            return chain.filter(exchange);
        }
        if (WHITELIST.stream().anyMatch(p -> MATCHER.match(p, path))) {
            return chain.filter(exchange.mutate()
                    .request(stripForgedHeaders(request).build())
                    .build());
        }

        String auth = request.getHeaders().getFirst(HttpHeaders.AUTHORIZATION);
        if (auth == null || !auth.startsWith("Bearer ") || auth.substring(7).trim().isEmpty()) {
            if (HttpMethod.GET.equals(request.getMethod())
                    && PUBLIC_GET.stream().anyMatch(p -> MATCHER.match(p, path))) {
                // 匿名公开浏览：同样剥离伪造的 X-User-* 头，下游按"未登录访客"处理
                return chain.filter(exchange.mutate()
                        .request(stripForgedHeaders(request).build())
                        .build());
            }
            return unauthorized(exchange, "缺少访问令牌");
        }
        String token = auth.substring(7).trim();

        Claims claims;
        try {
            claims = Jwts.parser().verifyWith(key()).build()
                    .parseSignedClaims(token).getPayload();
        } catch (ExpiredJwtException e) {
            return unauthorized(exchange, "登录已过期，请重新登录");
        } catch (Exception e) {
            log.warn("token 校验失败: {}", e.getMessage());
            return unauthorized(exchange, "无效的访问令牌");
        }

        Object uid = claims.get("uid");
        if (uid == null) {
            // 合法签名但缺 uid 的 token 无法识别身份，直接拒绝（不能把 "null" 透传给下游）
            return unauthorized(exchange, "无效的访问令牌");
        }

        // 黑名单 ID：新 token 用 jti；重启前签发的旧 token 没有 jti，退化为整串 token 的 SHA-256（与 auth 登出同一规则）
        String jti = claims.getId();
        String blacklistId = (jti != null && !jti.isBlank()) ? jti : sha256Hex(token);
        return redisTemplate.hasKey(BLACKLIST_PREFIX + blacklistId)
                .onErrorResume(e -> {
                    log.warn("查询登出黑名单失败（降级放行）: {}", e.getMessage());
                    return Mono.just(false);
                })
                .defaultIfEmpty(false)
                .flatMap(blocked -> blocked
                        ? unauthorized(exchange, "登录已失效，请重新登录")
                        : proceed(exchange, chain, request, claims, uid, path));
    }

    private Mono<Void> proceed(ServerWebExchange exchange, GatewayFilterChain chain,
                               ServerHttpRequest request, Claims claims, Object uid, String path) {
        Object rolesObj = claims.get("roles");
        String roles = rolesObj instanceof List<?> list
                ? list.stream().map(String::valueOf).collect(Collectors.joining(","))
                : "";

        // 角色分离（AI 服务）：学生只能用业务问答 /api/ai/v1/qa 与推荐问题 /api/ai/v1/suggestions；
        // 写知识库（/v1/index）、底层模型与调试接口（/v1/chat、/v1/embed、/v1/score、/v1/rag/search）仅管理员/教师可调。
        // /api/ai/health 已在上方白名单放行。
        if (path.startsWith("/api/ai/") && !"/api/ai/v1/qa".equals(path)
                && !"/api/ai/v1/suggestions".equals(path)
                && !hasAnyRole(roles, "role_admin", "role_teacher")) {
            log.warn("越权拦截: uid={} roles={} {} {}", uid, roles, request.getMethod(), path);
            return forbidden(exchange, "无权限调用该接口");
        }

        ServerHttpRequest mutated = stripForgedHeaders(request)
                .header("X-User-Id", String.valueOf(uid))
                .header("X-Username", nullSafe(claims.get("uname")))
                .header("X-User-Name", nullSafe(claims.get("name")))
                .header("X-Tenant", nullSafe(claims.get("tenant")))
                .header("X-Roles", roles)
                .build();
        return chain.filter(exchange.mutate().request(mutated).build());
    }

    private ServerHttpRequest.Builder stripForgedHeaders(ServerHttpRequest request) {
        return request.mutate().headers(h -> {
            h.remove("X-User-Id");
            h.remove("X-Username");
            h.remove("X-User-Name");
            h.remove("X-Tenant");
            h.remove("X-Roles");
        });
    }

    private String nullSafe(Object v) {
        return v == null ? "" : String.valueOf(v);
    }

    private SecretKey key() {
        return Keys.hmacShaKeyFor(secret.getBytes(StandardCharsets.UTF_8));
    }

    private String sha256Hex(String text) {
        try {
            MessageDigest md = MessageDigest.getInstance("SHA-256");
            return HexFormat.of().formatHex(md.digest(text.getBytes(StandardCharsets.UTF_8)));
        } catch (Exception e) {
            throw new IllegalStateException(e);
        }
    }

    private boolean hasAnyRole(String roles, String... wanted) {
        if (roles == null || roles.isEmpty()) {
            return false;
        }
        for (String r : roles.split(",")) {
            String t = r.trim();
            for (String w : wanted) {
                if (w.equals(t)) {
                    return true;
                }
            }
        }
        return false;
    }

    private boolean isSuspiciousPath(String rawPath) {
        String p = rawPath.toLowerCase(java.util.Locale.ROOT);
        return p.contains("..")
                || p.contains("//")
                || p.contains(";")
                || p.contains("\\")
                || p.contains("%2e")
                || p.contains("%2f")
                || p.contains("%5c")
                || p.contains("%00")
                || p.indexOf('\0') >= 0;
    }

    private Mono<Void> badRequest(ServerWebExchange exchange, String msg) {
        ServerHttpResponse response = exchange.getResponse();
        response.setStatusCode(HttpStatus.BAD_REQUEST);
        response.getHeaders().setContentType(MediaType.APPLICATION_JSON);
        String body = "{\"code\":400,\"msg\":\"" + msg + "\",\"data\":null}";
        DataBuffer buffer = response.bufferFactory()
                .wrap(body.getBytes(StandardCharsets.UTF_8));
        return response.writeWith(Mono.just(buffer));
    }

    private Mono<Void> forbidden(ServerWebExchange exchange, String msg) {
        ServerHttpResponse response = exchange.getResponse();
        response.setStatusCode(HttpStatus.FORBIDDEN);
        response.getHeaders().setContentType(MediaType.APPLICATION_JSON);
        String body = "{\"code\":403,\"msg\":\"" + msg + "\",\"data\":null}";
        DataBuffer buffer = response.bufferFactory()
                .wrap(body.getBytes(StandardCharsets.UTF_8));
        return response.writeWith(Mono.just(buffer));
    }

    private Mono<Void> unauthorized(ServerWebExchange exchange, String msg) {
        ServerHttpResponse response = exchange.getResponse();
        response.setStatusCode(HttpStatus.UNAUTHORIZED);
        response.getHeaders().setContentType(MediaType.APPLICATION_JSON);
        String body = "{\"code\":401,\"msg\":\"" + msg + "\",\"data\":null}";
        DataBuffer buffer = response.bufferFactory()
                .wrap(body.getBytes(StandardCharsets.UTF_8));
        return response.writeWith(Mono.just(buffer));
    }

    @Override
    public int getOrder() {
        return -100;
    }
}