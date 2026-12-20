package com.kexiaomiao.common.security;

import io.jsonwebtoken.Claims;
import io.jsonwebtoken.ExpiredJwtException;
import io.jsonwebtoken.JwtException;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.util.List;

import static org.junit.jupiter.api.Assertions.*;

/**
 * P1-5 纯逻辑单测：JWT 签发/解析/登录态还原/防篡改/过期/错误密钥。
 */
class JwtUtilTest {

    private JwtUtil util(String secret, long expireMinutes) {
        JwtProperties p = new JwtProperties();
        p.setSecret(secret);
        p.setExpireMinutes(expireMinutes);
        p.setIssuer("kexiaomiao");
        return new JwtUtil(p);
    }

    private final JwtUtil jwt = util("kexiaomiao-dev-secret-key-please-change-in-prod-2026", 720);

    private LoginUser sampleUser() {
        return LoginUser.builder()
                .userId(42L).username("teacher").name("张老师")
                .tenantCode("gitee").roles(List.of("role_teacher", "role_admin"))
                .build();
    }

    @Test
    @DisplayName("签发→解析→还原 LoginUser：uid/uname/name/tenant/roles/jti/iss/sub/exp 全部正确")
    void generateParseRoundTrip() {
        String token = jwt.generate(sampleUser());
        assertNotNull(token);
        assertEquals(3, token.split("\\.").length);

        Claims claims = jwt.parse(token);
        assertEquals("kexiaomiao", claims.getIssuer());
        assertEquals("42", claims.getSubject());
        assertEquals(42L, claims.get(JwtUtil.CLAIM_USER_ID, Number.class).longValue());
        assertEquals("teacher", claims.get(JwtUtil.CLAIM_USERNAME, String.class));
        assertEquals("张老师", claims.get(JwtUtil.CLAIM_NAME, String.class));
        assertEquals("gitee", claims.get(JwtUtil.CLAIM_TENANT, String.class));
        assertNotNull(claims.getId(), "必须带 jti 供登出黑名单使用");
        assertNotNull(claims.getIssuedAt());
        assertNotNull(claims.getExpiration());
        long ttlMs = claims.getExpiration().getTime() - claims.getIssuedAt().getTime();
        assertEquals(720 * 60_000L, ttlMs);

        LoginUser user = jwt.toLoginUser(claims);
        assertEquals(42L, user.getUserId());
        assertEquals("teacher", user.getUsername());
        assertEquals("张老师", user.getName());
        assertEquals("gitee", user.getTenantCode());
        assertEquals(List.of("role_teacher", "role_admin"), user.getRoles());
    }

    @Test
    @DisplayName("同一用户连续签发两次：jti 不同（旧 token 登出不影响新 token）")
    void twoTokensHaveDifferentJti() {
        String t1 = jwt.generate(sampleUser());
        String t2 = jwt.generate(sampleUser());
        assertNotEquals(t1, t2);
        assertNotEquals(jwt.parse(t1).getId(), jwt.parse(t2).getId());
    }

    @Test
    @DisplayName("过期 token 必须被拒绝（exp 早于当前时间）")
    void expiredTokenRejected() {
        JwtUtil expiredUtil = util("kexiaomiao-dev-secret-key-please-change-in-prod-2026", -1);
        String expired = expiredUtil.generate(sampleUser());
        assertThrows(ExpiredJwtException.class, () -> jwt.parse(expired));
    }

    @Test
    @DisplayName("篡改签名后的 token 必须被拒绝")
    void tamperedSignatureRejected() {
        String token = jwt.generate(sampleUser());
        char last = token.charAt(token.length() - 1);
        char replaced = last == 'A' ? 'B' : 'A';
        String tampered = token.substring(0, token.length() - 1) + replaced;
        assertThrows(JwtException.class, () -> jwt.parse(tampered));
    }

    @Test
    @DisplayName("用不同密钥解析 token 必须失败（防伪造）")
    void wrongSecretRejected() {
        String token = jwt.generate(sampleUser());
        JwtUtil other = util("another-secret-key-with-at-least-32-bytes-000000", 720);
        assertThrows(JwtException.class, () -> other.parse(token));
    }

    @Test
    @DisplayName("非法格式 token 抛 JwtException；expireSeconds 按分钟换算")
    void malformedTokenAndExpireSeconds() {
        assertThrows(JwtException.class, () -> jwt.parse("not-a-jwt"));
        assertEquals(720L * 60L, jwt.getExpireSeconds());
        assertEquals(0L, util("kexiaomiao-dev-secret-key-please-change-in-prod-2026", 0).getExpireSeconds());
    }

    @Test
    @DisplayName("角色为空/未设置时生成的 token 可解析且 roles 为 null")
    void tokenWithoutRoles() {
        LoginUser user = LoginUser.builder().userId(5L).username("student").roles(null).build();
        Claims claims = jwt.parse(jwt.generate(user));
        LoginUser parsed = jwt.toLoginUser(claims);
        assertEquals(5L, parsed.getUserId());
        assertNull(parsed.getRoles());
    }
}