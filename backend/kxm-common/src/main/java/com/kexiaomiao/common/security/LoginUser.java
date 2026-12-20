package com.kexiaomiao.common.security;

import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.io.Serializable;
import java.util.List;

/**
 * 登录态。网关解析 JWT 后通过请求头透传，业务服务用 UserContext 取用。
 */
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class LoginUser implements Serializable {

    private Long userId;
    private String username;
    private String name;
    private String tenantCode;
    private List<String> roles;
}