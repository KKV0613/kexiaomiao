package com.kexiaomiao.score.dto;

import lombok.Data;

import java.time.LocalDateTime;
import java.util.List;

/**
 * A4 学习诊断（学生端「问小喵 · 我的学情」）。
 *
 * <p>设计约定：成绩事实由后端按最近一次已发布考试计算，模型只负责解释与给建议；
 * 成绩依据（weakTop3 等）与课件依据（courseCitations）分开返回，前端分开标注。
 */
@Data
public class DiagnosisVO {

    /** 当前课程是否已有可分析的已发布考试 */
    private Boolean hasData;
    /** 无数据或降级时的中文提示 */
    private String message;
    private Long courseId;
    private Long recordId;
    private Long examId;
    private String examName;
    private Integer score;
    private Integer totalScore;
    /** 整卷得分率（百分比，四舍五入取整） */
    private Integer scoreRate;
    private Integer correctNumber;
    private Integer inCorrectNumber;
    private LocalDateTime submittedAt;
    /** 当前课程本人所有成绩已发布的考试，按时间倒序；支持学情页切换 */
    private List<DiagnosisExamVO> availableExams;
    /** 得分率 < 60% 的题按失分从高到低取 Top3；没有薄弱题时为空列表 */
    private List<WeakQuestion> weakTop3;

    /** AI 解释是否可用；模型超时/失败时仍返回上面的成绩事实 */
    private Boolean aiAvailable;
    private String aiMessage;
    private String aiSummary;
    /** 课件依据：仅包含被检索到的课件片段（模型引用时按 index 对应） */
    private List<CourseCitation> courseCitations;
    private String provider;
    private String model;
    private Boolean degraded;
    private String fallbackTo;

    @Data
    public static class WeakQuestion {
        private Integer questionNo;
        private Long subjectId;
        private Integer type;
        private String typeName;
        private String subjectName;
        private String studentAnswer;
        private String rightAnswer;
        private Integer score;
        private Integer fullScore;
        /** 本题得分率（百分比，四舍五入取整） */
        private Integer scoreRate;
        private Integer lostScore;
        private String teacherComment;
    }

    @Data
    public static class CourseCitation {
        private Integer index;
        private String title;
        private Integer chunkIndex;
        private Double score;
        private String text;
    }
}