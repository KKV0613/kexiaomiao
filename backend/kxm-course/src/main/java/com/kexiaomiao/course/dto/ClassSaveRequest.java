package com.kexiaomiao.course.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import lombok.Data;

/** 建班请求（A2） */
@Data
public class ClassSaveRequest {

    @NotBlank(message = "班级名称不能为空")
    @Size(max = 64, message = "班级名称不能超过 64 个字符")
    private String className;
}