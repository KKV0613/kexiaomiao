package com.kexiaomiao.score.dto;

import lombok.Data;

import java.time.LocalDateTime;

/** 学情页可切换的已发布考试（仅本人、且成绩已发布）。 */
@Data
public class DiagnosisExamVO {
    private Long recordId;
    private Long examId;
    private String examName;
    private Integer score;
    private Integer totalScore;
    private LocalDateTime submittedAt;
}