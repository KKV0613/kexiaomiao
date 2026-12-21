package com.kexiaomiao.exam.dto;

import lombok.Data;

import java.time.LocalDateTime;
import java.util.List;

/**
 * 试卷内部视图（供 kxm-score 通过 OpenFeign 读取）。
 *
 * <p>为什么要有这个 DTO：成绩服务要判分、要显示"某某考试 25 分"，就必须知道试卷名、总分、时长
 * 和卷面题目引用。但试卷表属于测验服务，成绩服务**不允许**直连 kxm_exam 库的 exam_examination 表，
 * 所以只能由测验服务把这几项"喂"过去。
 */
@Data
public class ExamInnerDTO {

    private Long id;
    private String examinationName;
    /** A4 学情：所属课程 id（成绩服务按课程筛选最近一次已发布考试） */
    private Long courseId;
    /** 0 考试 / 1 练习 */
    private Integer type;
    /** 0 草稿 / 1 已发布 */
    private Integer status;
    private Integer totalScore;
    private Integer durationMinute;
    /** 允许作答次数：0 = 不限次；score 侧要据此拦住"考了 N 次还来"的请求 */
    private Integer maxExamCnt;
    private LocalDateTime startTime;
    private LocalDateTime endTime;
    /** R3：阅卷方式 0 人工阅 / 1 AI 辅助（=1 时主观题交卷后进 AI 异步评分队列） */
    private Integer gradeMode;
    /** 卷面题目（按 sort 排好序；只给 type + id，题干内容由题库服务提供） */
    private List<SubjectLink> subjects;

    @Data
    public static class SubjectLink {
        /** 0 单选 / 1 简答 / 2 判断 / 3 多选 / 4 填空 */
        private Integer type;
        private Long id;
        private Integer sort;
    }
}