package com.kexiaomiao.auth.dto;

/** 图形验证码响应：image 为可直接放进 img src 的 data URL */
public record CaptchaVO(String captchaKey, String image, int expiresIn) {
}