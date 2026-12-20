package com.kexiaomiao.question.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.Data;
import lombok.EqualsAndHashCode;

/** 选择题选项（A/B/C/D） */
@Data
@EqualsAndHashCode(callSuper = true)
@TableName("exam_subject_option")
public class ExamSubjectOption extends BaseAudit {

    @TableId(type = IdType.AUTO)
    private Long id;

    /** 指向 exam_subject_choices.id */
    private Long subjectChoicesId;
    private String optionName;
    private String optionContent;
    private Integer sort;
}