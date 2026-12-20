package com.kexiaomiao.system.dto;

import lombok.Data;

import java.time.LocalDateTime;

/** 行政班展示对象（含学生人数） */
@Data
public class CohortVO {
    private Long id;
    private String cohortName;
    private String grade;
    private String major;
    private String college;
    private String remark;
    private Integer status;
    private Integer studentCount;
    private LocalDateTime createTime;
}