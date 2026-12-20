package com.kexiaomiao.question.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.Data;
import lombok.EqualsAndHashCode;

/** 填空题（多个空用 | 分隔） */
@Data
@EqualsAndHashCode(callSuper = true)
@TableName("exam_subject_fill_blank")
public class ExamSubjectFillBlank extends BaseAudit {

    @TableId(type = IdType.AUTO)
    private Long id;

    private Long categoryId;
    private String subjectName;
    private String answer;
    private Integer score;
    private String analysis;
    private Integer level;
    private Integer sort;
}