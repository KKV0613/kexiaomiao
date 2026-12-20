package com.kexiaomiao.course.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import lombok.Data;

import java.time.LocalDate;

/** 学期起始日配置保存请求（R2.6） */
@Data
public class TermConfigSaveRequest {

    @NotBlank(message = "学期不能为空")
    @Pattern(regexp = "\\d{4}-\\d{4}-[12]", message = "学期格式应为 2026-2027-1")
    private String term;

    @NotNull(message = "第 1 周起始日不能为空")
    private LocalDate startDate;

    private String remark;
}