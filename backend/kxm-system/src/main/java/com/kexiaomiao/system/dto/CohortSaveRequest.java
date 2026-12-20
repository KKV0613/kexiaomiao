package com.kexiaomiao.system.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import lombok.Data;

/** 新建/编辑行政班请求（R1） */
@Data
public class CohortSaveRequest {

    @NotBlank(message = "行政班名称不能为空")
    @Size(max = 64, message = "行政班名称不能超过 64 个字")
    private String cohortName;

    @Size(max = 16, message = "年级不能超过 16 个字")
    private String grade;

    @Size(max = 64, message = "专业不能超过 64 个字")
    private String major;

    @Size(max = 64, message = "学院不能超过 64 个字")
    private String college;

    @Size(max = 255, message = "备注不能超过 255 个字")
    private String remark;
}