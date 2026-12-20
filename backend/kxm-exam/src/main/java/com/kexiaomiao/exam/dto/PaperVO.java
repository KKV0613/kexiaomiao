package com.kexiaomiao.exam.dto;

import lombok.Data;

import java.time.LocalDateTime;
import java.util.List;

/** 试卷视图（学生作答、教师预览共用；answersIncluded 决定是否带答案） */
@Data
public class PaperVO {

    private Long id;
    private String examinationName;
    private Integer type;
    private Integer status;
    private Integer totalScore;
    private Integer durationMinute;
    /** 允许作答次数：0 = 不限次 */
    private Integer maxExamCnt;
    private String attention;
    private String remark;
    private String tags;
    private Long courseId;
    private LocalDateTime startTime;
    private LocalDateTime endTime;
    /** R3：阅卷方式 0 人工 / 1 AI 辅助 */
    private Integer gradeMode;
    /** R3：组卷来源 0 手动 / 1 文件导入 */
    private Integer source;
    private String sourceFile;
    private Integer questionCount;
    private List<QuestionVO> questions;
}