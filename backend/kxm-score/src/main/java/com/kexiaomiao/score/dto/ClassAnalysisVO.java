package com.kexiaomiao.score.dto;

import lombok.Data;

import java.util.ArrayList;
import java.util.List;

/**
 * R5-4 班级成绩分析（按「试卷 × 班级」）：所有分数段与题目难度都按「得分率」口径，
 * 避免不同试卷总分不同导致分布不可比。
 */
@Data
public class ClassAnalysisVO {

    private Long examId;
    private String examName;
    private Long classId;
    private String className;
    private Integer scoreReleased;
    private Integer totalScore;
    /** 班级已加入人数（应到/在班人数） */
    private Integer memberCount;
    /** 已交卷人数 */
    private Integer submittedCount;
    /** 缺考人数（已截止仍未交卷；未截止为 0，不计入平均分/及格率/优秀率/分数段） */
    private Integer absentCount;
    /** 提交率 = 已交卷 / 班级人数 */
    private Double submitRate;
    /** 平均原始分 */
    private Double avgScore;
    /** 平均得分率（0~100） */
    private Double avgRate;
    private Integer maxScore;
    private Double maxRate;
    private Integer minScore;
    private Double minRate;
    /** 及格率（得分率 >= 60%） */
    private Double passRate;
    /** 优秀率（得分率 >= 90%） */
    private Double excellentRate;
    private List<Bucket> buckets = new ArrayList<>();
    private List<QuestionStat> questions = new ArrayList<>();

    @Data
    public static class Bucket {
        private String label;
        private String range;
        private Integer count;
        private Double rate;

        public Bucket(String label, String range, Integer count) {
            this.label = label;
            this.range = range;
            this.count = count;
        }
    }

    @Data
    public static class QuestionStat {
        private Integer no;
        private Long subjectId;
        private Integer type;
        private String typeName;
        private String title;
        private Integer fullScore;
        private Double avgScore;
        /** 平均得分率（0~100） */
        private Double avgRate;
        /** 客观题满分正确率（0~100）；主观题为 null */
        private Double correctRate;
    }
}