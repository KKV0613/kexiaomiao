package com.kexiaomiao.course.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import lombok.Data;

/** 学生凭邀请码入班请求（A2） */
@Data
public class ClassJoinRequest {

    @NotBlank(message = "邀请码不能为空")
    @Size(max = 16, message = "邀请码格式不正确")
    private String inviteCode;
}