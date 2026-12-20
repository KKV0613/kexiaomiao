package com.kexiaomiao.score.dto;

import lombok.Data;

import java.time.LocalDateTime;
import java.util.List;

/** 交卷后的复盘：卷面（带答案）+ 我的答案 + 得分 */
@Data
public class RecordDetailVO {

    private Long recordId;
    private String examName;
    private Integer score;
    private Integer totalScore;
    private Integer correctNumber;
    private Integer inCorrectNumber;
    private Integer submitStatus;
    private LocalDateTime startTime;
    private LocalDateTime endTime;
    private List<SubmitResultVO.Detail> answers;
}