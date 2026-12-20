package com.kexiaomiao.score.dto;

import lombok.Data;

/** 发布 / 撤回成绩请求：按「试卷 × 班级」 */
@Data
public class ScoreReleaseRequest {
    private Long examId;
    private Long classId;
}