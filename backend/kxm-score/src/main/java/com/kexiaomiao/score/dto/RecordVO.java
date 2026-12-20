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
    /** R5：成绩是否已对学生发布（我的成绩接口始终返回；教师全量成绩默认为 null 不脱敏） */
    private Boolean scoreReleased;
    private LocalDateTime startTime;
    private LocalDateTime endTime;
}