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
        /** R5-3：答案行 id（教师终评用） */
        private Long answerId;
        /** R5-3：主观题阅卷：AI 建议分 / AI 评语 / AI 改进建议（仅教师可见） */
        private Integer aiScore;
        private String aiDimensions;
        private String aiComment;
        private String aiSuggestion;
        /** R5-3：教师终评分 / 教师评语（发布后学生可见评语） */
        private Integer teacherScore;
        private String teacherComment;
        /** R5-3 主观题批阅状态：0 待评分 / 1 AI 评分中 / 2 AI 已评待复核 / 3 已批完 */
        private Integer gradeStatus;
    }
}