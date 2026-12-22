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
    /** A4 学情：所属课程 id（由试卷元数据补齐） */
    private Long courseId;
    private String examName;
    private Integer score;
    private Integer totalScore;
    private Integer correctNumber;
    private Integer inCorrectNumber;
    private Integer submitStatus;
    /** 这份答卷里还未教师终评的非空主观题数（0 = 主观题已批改完） */
    private Integer pendingReviewCount;
    /** R5：成绩是否已对学生发布（我的成绩接口始终返回；教师全量成绩默认为 null 不脱敏） */
    private Boolean scoreReleased;
    private LocalDateTime startTime;
    private LocalDateTime endTime;
    /** 缺考标记：成绩已发布且考试已截止，但该生没有交卷（recordId 为空，无分数/无复盘） */
    private Boolean absent;
}