package com.kexiaomiao.auth.controller;

import com.kexiaomiao.api.dto.LoginRequest;
import com.kexiaomiao.api.dto.LoginResponse;
import com.kexiaomiao.api.dto.UserInfoVO;
import com.kexiaomiao.auth.dto.CaptchaVO;
import com.kexiaomiao.auth.dto.ChangePasswordRequest;
import com.kexiaomiao.auth.dto.RegisterRequest;
import com.kexiaomiao.auth.service.AuthService;
import com.kexiaomiao.auth.service.CaptchaService;
import com.kexiaomiao.common.context.UserContext;
import com.kexiaomiao.common.security.LoginUser;
import com.kexiaomiao.common.web.Result;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/auth")
@RequiredArgsConstructor
public class AuthController {

    private final AuthService authService;
    private final CaptchaService captchaService;

    @PostMapping("/login")
    public Result<LoginResponse> login(@Valid @RequestBody LoginRequest request) {
        return Result.ok(authService.login(request));
    }

    @GetMapping("/me")
    public Result<UserInfoVO> me() {
        LoginUser current = UserContext.get();
        return Result.ok(authService.currentUser(UserContext.userId(),
                current == null ? null : current.getUsername()));
    }

    @PostMapping("/logout")
    public Result<Void> logout(@RequestHeader(value = "Authorization", required = false) String authorization) {
        String token = null;
        if (authorization != null && authorization.startsWith("Bearer ")) {
            token = authorization.substring(7).trim();
        }
        authService.logout(UserContext.userId(), token);
        return Result.ok();
    }

    /** 教师注册（公开接口；网关 /api/auth/register 白名单放行）。注意：/auth/me 是唯一带学籍的接口 */
    @PostMapping("/register")
    public Result<UserInfoVO> register(@Valid @RequestBody RegisterRequest request) {
        return Result.ok(authService.registerTeacher(request));
    }

    /** 登录后修改自己的密码 */
    @PostMapping("/password")
    public Result<Void> changePassword(@Valid @RequestBody ChangePasswordRequest request) {
        authService.changePassword(UserContext.userId(), request);
        return Result.ok();
    }

    @GetMapping("/captcha")
    public Result<CaptchaVO> captcha() {
        return Result.ok(captchaService.create());
    }
}