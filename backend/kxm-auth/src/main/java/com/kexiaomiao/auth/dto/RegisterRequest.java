package com.kexiaomiao.auth.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import lombok.Data;

/** 教师注册（R2）：学生不开放自助注册 */
@Data
public class RegisterRequest {
    @NotBlank(message = "工号不能为空")
    @Size(max = 32, message = "工号过长")
    private String identifier;
    @NotBlank(message = "姓名不能为空")
    @Size(max = 32, message = "姓名过长")
    private String name;
    @NotBlank(message = "密码不能为空")
    private String password;
    @NotBlank(message = "学院不能为空")
    private String college;
    private String phone;
}
