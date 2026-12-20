package com.kexiaomiao.score.dto;

import lombok.Data;

import java.time.LocalDateTime;

/** 成绩列表项 */
@Data
public class RecordVO {

    private Long recordId;
    /** 答卷人（教师查看全量成绩时用于区分学生） */
    private Long userId;
    private Long examId;
    private String examName;
    private Integer score;
    private Integer totalScore;
    private Integer correctNumber;
    private Integer inCorrectNumber;
    private Integer submitStatus;
    private LocalDateTime startTime;
    private LocalDateTime endTime;
}