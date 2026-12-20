package com.kexiaomiao.score.dto;

import lombok.Data;

import java.util.List;

/** 交卷判分结果 */
@Data
public class SubmitResultVO {

    private Long recordId;
    private Integer score;
    private Integer totalScore;
    private Integer correctNumber;
    private Integer inCorrectNumber;
    /** 需要人工/AI 复核的题数（简答题） */
    private Integer pendingManual;
    private List<Detail> details;

    @Data
    public static class Detail {
        private Long subjectId;
        private Integer type;
        private String typeName;
        /** 题干，复盘时直接展示，省一次前端请求 */
        private String subjectName;
        private String answer;
        private String rightAnswer;
        private Integer score;
        private Integer fullScore;
        private Boolean correct;
        /** 0 待判 / 1 已判 */
        private Integer markStatus;
    }
}