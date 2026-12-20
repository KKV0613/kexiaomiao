package com.kexiaomiao.exam.dto;

import jakarta.validation.constraints.NotEmpty;
import lombok.Data;

import java.util.List;

/** 按班发布请求：把试卷发布到若干班级 */
@Data
public class PublishToClassRequest {

    @NotEmpty(message = "请选择至少一个班级")
    private List<Long> classIds;
}