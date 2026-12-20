package com.kexiaomiao.common.security;

import lombok.Data;
import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.stereotype.Component;

@Data
@Component
@ConfigurationProperties(prefix = "kxm.jwt")
public class JwtProperties {

    /** HMAC 密钥，长度必须 >= 32 字节 */
    private String secret = "kexiaomiao-dev-secret-key-please-change-in-prod-2026";

    /** 有效期（分钟） */
    private long expireMinutes = 720;

    /** 签发者 */
    private String issuer = "kexiaomiao";
}