package com.kexiaomiao.score.dto;

import lombok.Data;

import java.time.LocalDateTime;

/** 教师「成绩发布台」一行：一张试卷 × 一个班级 */
@Data
public class ScoreConsoleVO {
    private Long bindingId;
    private Long examId;
    private String examName;
    private Long courseId;
    private Long classId;
    private String className;
    private Integer memberCount;
    private Integer submittedCount;
    /** 待教师复核的主观题数（grade_status != 3） */
    private Integer pendingReviewCount;
    private Integer scoreReleased;
    private LocalDateTime scoreReleaseTime;
    private LocalDateTime startTime;
    private LocalDateTime endTime;
}