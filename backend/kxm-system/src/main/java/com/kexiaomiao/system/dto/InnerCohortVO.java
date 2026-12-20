package com.kexiaomiao.system.dto;

import lombok.Data;

/** 服务间内部：行政班信息（供 kxm-course 排课校验用） */
@Data
public class InnerCohortVO {
    private Long id;
    private String cohortName;
    private String grade;
    private String major;
    private String college;
}