package com.kexiaomiao.common.security;

import io.jsonwebtoken.Claims;
import io.jsonwebtoken.Jwts;
import io.jsonwebtoken.security.Keys;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Component;

import javax.crypto.SecretKey;
import java.nio.charset.StandardCharsets;
import java.util.Date;
import java.util.List;
import java.util.UUID;

/**
 * JWT 工具（jjwt 0.12.x，jakarta 兼容）。
 */
@Slf4j
@Component
@RequiredArgsConstructor
public class JwtUtil {

    public static final String CLAIM_USER_ID = "uid";
    public static final String CLAIM_USERNAME = "uname";
    public static final String CLAIM_NAME = "name";
    public static final String CLAIM_TENANT = "tenant";
    public static final String CLAIM_ROLES = "roles";

    private final JwtProperties properties;

    private SecretKey key() {
        return Keys.hmacShaKeyFor(properties.getSecret().getBytes(StandardCharsets.UTF_8));
    }

    public String generate(LoginUser user) {
        Date now = new Date();
        Date exp = new Date(now.getTime() + properties.getExpireMinutes() * 60_000L);
        return Jwts.builder()
                .id(UUID.randomUUID().toString())   // jti：登出黑名单按它失效，旧 token 之间互不影响
                .issuer(properties.getIssuer())
                .subject(String.valueOf(user.getUserId()))
                .claim(CLAIM_USER_ID, user.getUserId())
                .claim(CLAIM_USERNAME, user.getUsername())
                .claim(CLAIM_NAME, user.getName())
                .claim(CLAIM_TENANT, user.getTenantCode())
                .claim(CLAIM_ROLES, user.getRoles())
                .issuedAt(now)
                .expiration(exp)
                .signWith(key())
                .compact();
    }

    public Claims parse(String token) {
        return Jwts.parser()
                .verifyWith(key())
                .build()
                .parseSignedClaims(token)
                .getPayload();
    }

    @SuppressWarnings("unchecked")
    public LoginUser toLoginUser(Claims claims) {
        return LoginUser.builder()
                .userId(claims.get(CLAIM_USER_ID, Number.class) == null
                        ? null : claims.get(CLAIM_USER_ID, Number.class).longValue())
                .username(claims.get(CLAIM_USERNAME, String.class))
                .name(claims.get(CLAIM_NAME, String.class))
                .tenantCode(claims.get(CLAIM_TENANT, String.class))
                .roles((List<String>) claims.get(CLAIM_ROLES, List.class))
                .build();
    }

    public long getExpireSeconds() {
        return properties.getExpireMinutes() * 60L;
    }
}