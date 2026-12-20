package com.kexiaomiao.question.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.Data;
import lombok.EqualsAndHashCode;

/** 选择题（单选 type=0 / 多选 type=3 共用一张表，用 choicesType 区分） */
@Data
@EqualsAndHashCode(callSuper = true)
@TableName("exam_subject_choices")
public class ExamSubjectChoice extends BaseAudit {

    @TableId(type = IdType.AUTO)
    private Long id;

    private Long categoryId;
    private String subjectName;
    /** 0 单选 / 3 多选 */
    private Integer choicesType;
    private String answer;
    private Integer score;
    private String analysis;
    private Integer level;
    private Integer sort;
}