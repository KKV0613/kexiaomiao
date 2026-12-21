package com.kexiaomiao.score.dto;

import lombok.Data;

import java.time.LocalDateTime;
import java.util.List;

/** 试卷内部视图（与 kxm-exam 的 ExamInnerDTO 字段一一对应，靠 JSON 字段名对齐，不共享代码） */
@Data
public class ExamInnerDTO {

    private Long id;
    private String examinationName;
    /** A4 学情：所属课程 id（与 kxm-exam 的 ExamInnerDTO 字段名对齐） */
    private Long courseId;
    private Integer type;
    private Integer status;
    private Integer totalScore;
    private Integer durationMinute;
    /** 允许作答次数：0 = 不限次 */
    private Integer maxExamCnt;
    private LocalDateTime startTime;
    private LocalDateTime endTime;
    /** R5-2：阅卷方式 0 人工阅 / 1 AI 辅助（与 kxm-exam 的 ExamInnerDTO 字段名对齐） */
    private Integer gradeMode;
    private List<SubjectLink> subjects;

    @Data
    public static class SubjectLink {
        private Integer type;
        private Long id;
        private Integer sort;
    }
}