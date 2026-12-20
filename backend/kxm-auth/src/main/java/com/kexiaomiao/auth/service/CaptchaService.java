package com.kexiaomiao.auth.service;

import com.kexiaomiao.auth.dto.CaptchaVO;
import com.kexiaomiao.common.exception.BizException;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.data.redis.core.RedisTemplate;
import org.springframework.stereotype.Service;
import org.springframework.util.StringUtils;

import javax.imageio.ImageIO;
import java.awt.Color;
import java.awt.Font;
import java.awt.Graphics2D;
import java.awt.RenderingHints;
import java.awt.geom.AffineTransform;
import java.awt.image.BufferedImage;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.security.SecureRandom;
import java.time.Duration;
import java.util.Base64;
import java.util.UUID;

/**
 * 图形验证码：生成 4 位码写入 Redis（120s 过期），一次性校验（无论对错校验后即删除）。
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class CaptchaService {

    public static final String KEY_PREFIX = "kxm:captcha:";
    public static final int TTL_SECONDS = 120;
    /** 去掉 0/O/1/I 这类肉眼易混字符 */
    private static final String CHARS = "23456789ABCDEFGHJKLMNPQRSTUVWXYZ";
    private static final int LENGTH = 4;

    private final RedisTemplate<String, Object> redisTemplate;
    private final SecureRandom random = new SecureRandom();

    public CaptchaVO create() {
        StringBuilder sb = new StringBuilder(LENGTH);
        for (int i = 0; i < LENGTH; i++) {
            sb.append(CHARS.charAt(random.nextInt(CHARS.length())));
        }
        String code = sb.toString();
        String key = UUID.randomUUID().toString().replace("-", "");
        try {
            redisTemplate.opsForValue().set(KEY_PREFIX + key, code, Duration.ofSeconds(TTL_SECONDS));
        } catch (Exception e) {
            log.error("写入验证码失败: {}", e.getMessage());
            throw BizException.serviceUnavailable("验证码服务暂不可用，请稍后重试");
        }
        return new CaptchaVO(key, "data:image/png;base64," + render(code), TTL_SECONDS);
    }

    public void verify(String key, String code) {
        String cacheKey = KEY_PREFIX + key;
        Object cached;
        try {
            cached = redisTemplate.opsForValue().get(cacheKey);
        } catch (Exception e) {
            log.error("读取验证码失败: {}", e.getMessage());
            throw BizException.serviceUnavailable("验证码服务暂不可用，请稍后重试");
        }
        if (cached == null) {
            throw BizException.badRequest("验证码已过期，请重新获取");
        }
        try {
            redisTemplate.delete(cacheKey);
        } catch (Exception e) {
            log.warn("删除验证码失败: {}", e.getMessage());
        }
        if (!StringUtils.hasText(code) || !String.valueOf(cached).equalsIgnoreCase(code.trim())) {
            throw BizException.badRequest("验证码错误");
        }
    }

    private String render(String code) {
        int w = 120;
        int h = 40;
        BufferedImage img = new BufferedImage(w, h, BufferedImage.TYPE_INT_RGB);
        Graphics2D g = img.createGraphics();
        try {
            g.setRenderingHint(RenderingHints.KEY_ANTIALIASING, RenderingHints.VALUE_ANTIALIAS_ON);
            g.setColor(new Color(245, 247, 250));
            g.fillRect(0, 0, w, h);
            // 干扰线
            for (int i = 0; i < 6; i++) {
                g.setColor(new Color(150 + random.nextInt(80), 150 + random.nextInt(80), 150 + random.nextInt(80)));
                g.drawLine(random.nextInt(w), random.nextInt(h), random.nextInt(w), random.nextInt(h));
            }
            g.setFont(new Font(Font.SANS_SERIF, Font.BOLD, 26));
            for (int i = 0; i < code.length(); i++) {
                g.setColor(new Color(20 + random.nextInt(110), 20 + random.nextInt(110), 20 + random.nextInt(110)));
                AffineTransform old = g.getTransform();
                g.rotate((random.nextDouble() - 0.5) * 0.5, 16 + i * 26, 26);
                g.drawString(String.valueOf(code.charAt(i)), 8 + i * 26, 29);
                g.setTransform(old);
            }
            // 噪点
            for (int i = 0; i < 40; i++) {
                g.setColor(new Color(120 + random.nextInt(100), 120 + random.nextInt(100), 120 + random.nextInt(100)));
                g.fillRect(random.nextInt(w), random.nextInt(h), 2, 2);
            }
        } finally {
            g.dispose();
        }
        try (ByteArrayOutputStream bos = new ByteArrayOutputStream()) {
            ImageIO.write(img, "png", bos);
            return Base64.getEncoder().encodeToString(bos.toByteArray());
        } catch (IOException e) {
            throw new IllegalStateException("验证码图片生成失败", e);
        }
    }
}