package com.kexiaomiao.api.dto;

import jakarta.validation.constraints.NotBlank;
import lombok.Data;

@Data
public class LoginRequest {

    @NotBlank(message = "用户名不能为空")
    private String username;

    @NotBlank(message = "密码不能为空")
    private String password;

    /** 验证码（预留，P1 接入 kaptcha 后启用） */
    private String captcha;

    private String captchaKey;
}