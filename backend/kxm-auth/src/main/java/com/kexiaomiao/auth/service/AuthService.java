package com.kexiaomiao.auth.service;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.kexiaomiao.api.dto.LoginRequest;
import com.kexiaomiao.api.dto.LoginResponse;
import com.kexiaomiao.api.dto.UserInfoVO;
import com.kexiaomiao.auth.dto.ChangePasswordRequest;
import com.kexiaomiao.auth.dto.RegisterRequest;
import com.kexiaomiao.auth.entity.SysUser;
import com.kexiaomiao.auth.entity.SysUserAuth;
import com.kexiaomiao.auth.mapper.SysUserAuthMapper;
import com.kexiaomiao.auth.mapper.SysUserMapper;
import com.kexiaomiao.common.config.KxmCommonProperties;
import com.kexiaomiao.common.exception.BizException;
import com.kexiaomiao.common.security.JwtUtil;
import com.kexiaomiao.common.security.LoginUser;
import io.jsonwebtoken.Claims;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.data.redis.core.RedisTemplate;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.StringUtils;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.time.Duration;
import java.time.LocalDateTime;
import java.util.Date;
import java.util.HexFormat;
import java.util.List;

@Slf4j
@Service
@RequiredArgsConstructor
public class AuthService {

    public static final String TOKEN_BLACKLIST_PREFIX = "kxm:token:blacklist:";
    private static final int IDENTITY_USERNAME = 1;
    private static final String BAD_CREDENTIALS_MSG = "账号或密码错误";

    private final SysUserAuthMapper userAuthMapper;
    private final SysUserMapper userMapper;
    private final PasswordEncoder passwordEncoder;
    private final JwtUtil jwtUtil;
    private final RedisTemplate<String, Object> redisTemplate;
    private final CaptchaService captchaService;
    private final KxmCommonProperties commonProperties;

    public LoginResponse login(LoginRequest request) {
        String username = request.getUsername() == null ? "" : request.getUsername().trim();
        if (username.isEmpty()) {
            throw BizException.badRequest("用户名不能为空");
        }
        verifyCaptchaIfPresent(request);

        SysUserAuth auth = userAuthMapper.selectOne(new LambdaQueryWrapper<SysUserAuth>()
                .eq(SysUserAuth::getIdentifier, username)
                .eq(SysUserAuth::getIdentityType, IDENTITY_USERNAME)
                .last("limit 1"));

        // 账号不存在与密码错误共用同一文案和错误码，避免泄露"账号是否存在"
        if (auth == null || !passwordEncoder.matches(request.getPassword(), auth.getCredential())) {
            throw BizException.unauthorized(BAD_CREDENTIALS_MSG);
        }

        SysUser user = userMapper.selectById(auth.getUserId());
        if (user == null) {
            throw BizException.unauthorized(BAD_CREDENTIALS_MSG);
        }
        if (user.getStatus() != null && user.getStatus() != 0) {
            throw BizException.forbidden("账号已被冻结，请联系管理员");
        }

        List<String> roles = userAuthMapper.selectRoleCodes(user.getId());
        LoginUser loginUser = LoginUser.builder()
                .userId(user.getId())
                .username(username)
                .name(user.getName())
                .tenantCode(user.getTenantCode())
                .roles(roles)
                .build();

        String token = jwtUtil.generate(loginUser);
        cacheToken(user.getId(), token);

        return LoginResponse.builder()
                .token(token)
                .tokenType("Bearer")
                .expiresIn(jwtUtil.getExpireSeconds())
                .user(toUserInfo(user, username))
                .roles(roles)
                .build();
    }

    public UserInfoVO currentUser(Long userId, String username) {
        if (userId == null) {
            throw BizException.unauthorized("未登录，无法访问该接口");
        }
        SysUser user = userMapper.selectById(userId);
        if (user == null) {
            throw BizException.unauthorized("账号不存在或已失效，请重新登录");
        }
        return toUserInfo(user, username);
    }

    /**
     * 登出：删登录缓存 + 把当前 token 的 jti 拉黑到其过期为止（网关校验，立即失效）。
     * 只影响当前这一个 token，不影响同一账号其他设备签发的 token。
     */
    public void logout(Long userId, String bearerToken) {
        try {
            if (userId != null) {
                redisTemplate.delete(tokenKey(userId));
            }
        } catch (Exception e) {
            log.warn("清理登录缓存失败: {}", e.getMessage());
        }
        if (!StringUtils.hasText(bearerToken)) {
            return;
        }
        try {
            Claims claims = jwtUtil.parse(bearerToken);
            Date exp = claims.getExpiration();
            if (exp != null) {
                long ttl = (exp.getTime() - System.currentTimeMillis()) / 1000;
                if (ttl > 0) {
                    // 优先 jti；重启前签发的旧 token 没有 jti，退化为整串 token 的 SHA-256，网关按同一规则查
                    String jti = claims.getId();
                    String blacklistId = StringUtils.hasText(jti) ? jti : sha256Hex(bearerToken);
                    redisTemplate.opsForValue().set(TOKEN_BLACKLIST_PREFIX + blacklistId, "1",
                            Duration.ofSeconds(ttl));
                }
            }
        } catch (Exception e) {
            log.warn("登出拉黑 token 失败: {}", e.getMessage());
        }
    }

    // ================= R2：教师注册（学生不开放自助注册）+ 登录后改密 =================

    /**
     * 教师自助注册：工号必须以 T / L 开头（如 T30101），注册后直接可用（role_teacher）。
     * 纯数字是学生学号 → 拒绝，学生账号由管理员 Excel 导入。
     */
    @Transactional(rollbackFor = Exception.class)
    public UserInfoVO registerTeacher(RegisterRequest req) {
        String identifier = req.getIdentifier() == null ? "" : req.getIdentifier().trim().toUpperCase();
        String name = req.getName() == null ? "" : req.getName().trim();
        String college = req.getCollege() == null ? "" : req.getCollege().trim();
        String password = req.getPassword() == null ? "" : req.getPassword();
        if (identifier.matches("^\\d+$")) {
            throw BizException.badRequest("学生账号由管理员统一导入，不支持自助注册");
        }
        if (!identifier.matches("^[TL]\\d{4,}$")) {
            throw BizException.badRequest("教师工号需以 T 或 L 开头，后接数字（如 T30101）");
        }
        if (name.isEmpty()) {
            throw BizException.badRequest("姓名不能为空");
        }
        if (college.isEmpty()) {
            throw BizException.badRequest("学院不能为空");
        }
        if (password.length() < 6 || password.length() > 32) {
            throw BizException.badRequest("密码长度需为 6-32 位");
        }
        Long exists = userAuthMapper.selectCount(new LambdaQueryWrapper<SysUserAuth>()
                .eq(SysUserAuth::getIdentifier, identifier)
                .eq(SysUserAuth::getIdentityType, IDENTITY_USERNAME));
        if (exists != null && exists > 0) {
            throw BizException.of("工号已被注册");
        }
        LocalDateTime now = LocalDateTime.now();
        SysUser user = new SysUser();
        user.setName(name);
        user.setPhone(req.getPhone());
        user.setStatus(0);
        user.setCollege(college);
        user.setCreator(identifier);
        user.setCreateTime(now);
        user.setOperator(identifier);
        user.setUpdateTime(now);
        user.setIsDeleted(0);
        user.setTenantCode("gitee");
        userMapper.insert(user);

        SysUserAuth auth = new SysUserAuth();
        auth.setUserId(user.getId());
        auth.setIdentityType(IDENTITY_USERNAME);
        auth.setIdentifier(identifier);
        auth.setCredential(passwordEncoder.encode(password));
        auth.setCreator(identifier);
        auth.setCreateTime(now);
        auth.setOperator(identifier);
        auth.setUpdateTime(now);
        auth.setIsDeleted(0);
        auth.setTenantCode("gitee");
        userAuthMapper.insert(auth);

        Long roleId = userAuthMapper.selectRoleId("role_teacher");
        if (roleId == null) {
            throw new IllegalStateException("缺少 role_teacher 角色");
        }
        userAuthMapper.insertUserRole(user.getId(), roleId, identifier, "gitee");

        return UserInfoVO.builder()
                .id(user.getId()).username(identifier).name(name).phone(user.getPhone())
                .status(0).tenantCode("gitee").roles(List.of("role_teacher")).college(college)
                .build();
    }

    /** 登录后修改密码：校验原密码，新密码 bcrypt 入库 */
    @Transactional(rollbackFor = Exception.class)
    public void changePassword(Long userId, ChangePasswordRequest req) {
        if (userId == null) {
            throw BizException.unauthorized("未登录，无法修改密码");
        }
        String oldPwd = req.getOldPassword() == null ? "" : req.getOldPassword();
        String newPwd = req.getNewPassword() == null ? "" : req.getNewPassword();
        if (newPwd.length() < 6 || newPwd.length() > 32) {
            throw BizException.badRequest("新密码长度需为 6-32 位");
        }
        if (newPwd.equals(oldPwd)) {
            throw BizException.badRequest("新密码不能与原密码相同");
        }
        SysUserAuth auth = userAuthMapper.selectOne(new LambdaQueryWrapper<SysUserAuth>()
                .eq(SysUserAuth::getUserId, userId)
                .eq(SysUserAuth::getIdentityType, IDENTITY_USERNAME)
                .last("limit 1"));
        if (auth == null || !passwordEncoder.matches(oldPwd, auth.getCredential())) {
            throw BizException.badRequest("原密码不正确");
        }
        userAuthMapper.updatePassword(userId, passwordEncoder.encode(newPwd));
    }
    /** 图形验证码（对齐 sg-exam ValidateCodeFilter 的"校验 + 开关"思路）：必填由 Nacos 的 captcha-enabled 控制 */
    private void verifyCaptchaIfPresent(LoginRequest request) {
        boolean required = commonProperties.isCaptchaEnabled();
        boolean keyPresent = StringUtils.hasText(request.getCaptchaKey());
        boolean codePresent = StringUtils.hasText(request.getCaptcha());
        if (!required && !keyPresent && !codePresent) {
            return;
        }
        if (!keyPresent || !codePresent) {
            throw BizException.badRequest("请输入验证码");
        }
        captchaService.verify(request.getCaptchaKey().trim(), request.getCaptcha());
    }

    private static String sha256Hex(String text) {
        try {
            MessageDigest md = MessageDigest.getInstance("SHA-256");
            return HexFormat.of().formatHex(md.digest(text.getBytes(StandardCharsets.UTF_8)));
        } catch (Exception e) {
            throw new IllegalStateException(e);
        }
    }

    private void cacheToken(Long userId, String token) {
        try {
            redisTemplate.opsForValue().set(tokenKey(userId), token,
                    Duration.ofSeconds(jwtUtil.getExpireSeconds()));
        } catch (Exception e) {
            // Redis 不可用时不阻断登录，仅记录日志（P1 起改为强校验）
            log.warn("写入登录缓存失败（不影响本次登录）: {}", e.getMessage());
        }
    }

    private String tokenKey(Long userId) {
        return "kxm:token:" + userId;
    }

    private UserInfoVO toUserInfo(SysUser user, String username) {
        return UserInfoVO.builder()
                .id(user.getId())
                .username(username)
                .name(user.getName())
                .email(user.getEmail())
                .phone(user.getPhone())
                .status(user.getStatus())
                .tenantCode(user.getTenantCode())
                .deptId(user.getDeptId())
                .build();
    }
}