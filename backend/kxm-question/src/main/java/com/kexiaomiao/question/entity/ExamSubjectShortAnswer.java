package com.kexiaomiao.question.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.Data;
import lombok.EqualsAndHashCode;

/** 简答题 */
@Data
@EqualsAndHashCode(callSuper = true)
@TableName("exam_subject_short_answer")
public class ExamSubjectShortAnswer extends BaseAudit {

    @TableId(type = IdType.AUTO)
    private Long id;

    private Long categoryId;
    private String subjectName;
    private String answer;
    private Integer score;
    private String analysis;
    private Integer level;
    /** 0 人工判 / 1 AI 辅助判（P3 用） */
    private Integer judgeType;
    private Integer sort;
}