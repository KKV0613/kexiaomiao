package com.kexiaomiao.score.dto;

import lombok.Data;

import java.time.LocalDateTime;
import java.util.List;

/** 交卷后的复盘：卷面（带答案）+ 我的答案 + 得分 */
@Data
public class RecordDetailVO {

    private Long recordId;
    private Long examId;
    /** A4 学情：所属课程 id */
    private Long courseId;
    private String examName;
    private Integer score;
    private Integer totalScore;
    private Integer correctNumber;
    private Integer inCorrectNumber;
    private Integer submitStatus;
    /** R5：成绩是否已对该生发布；false 时 score/correctNumber/rightAnswer 等均已脱敏为 null */
    private Boolean scoreReleased;
    private LocalDateTime startTime;
    private LocalDateTime endTime;
    private List<SubmitResultVO.Detail> answers;
}