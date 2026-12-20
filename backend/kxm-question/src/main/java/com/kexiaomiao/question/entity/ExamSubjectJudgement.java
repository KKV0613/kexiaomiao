package com.kexiaomiao.question.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.Data;
import lombok.EqualsAndHashCode;

/** 判断题 */
@Data
@EqualsAndHashCode(callSuper = true)
@TableName("exam_subject_judgement")
public class ExamSubjectJudgement extends BaseAudit {

    @TableId(type = IdType.AUTO)
    private Long id;

    private Long categoryId;
    private String subjectName;
    /** 1 正确 / 0 错误 */
    private String answer;
    private Integer score;
    private String analysis;
    private Integer level;
    private Integer sort;
}