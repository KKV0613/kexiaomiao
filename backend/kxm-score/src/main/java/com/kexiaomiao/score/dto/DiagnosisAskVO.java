package com.kexiaomiao.score.dto;

import lombok.Data;

import java.util.List;

/**
 * A4 错题追问 / 整体分析响应：答案仍带课件依据，成绩事实由后端算，不在模型侧改动。
 */
@Data
public class DiagnosisAskVO {

    private String answer;
    private List<DiagnosisVO.CourseCitation> courseCitations;
    private String provider;
    private String model;
    private Boolean degraded;
    private String fallbackTo;
}