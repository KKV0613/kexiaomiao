package com.kexiaomiao.system.dto;

import lombok.Data;

/** 学生分班请求：cohortId 为 null 表示移出行政班 */
@Data
public class AssignCohortRequest {
    private Long userId;
    private Long cohortId;
}