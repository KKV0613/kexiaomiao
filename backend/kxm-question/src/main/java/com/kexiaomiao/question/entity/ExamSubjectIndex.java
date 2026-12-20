package com.kexiaomiao.question.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.Data;
import lombok.EqualsAndHashCode;

/**
 * 题目索引表（底座设计）：type + subject_id 指向具体题型表。
 * 试卷只存 subject_id，题型靠这张表反查，避免在关联表里冗余 type。
 */
@Data
@EqualsAndHashCode(callSuper = true)
@TableName("exam_subjects")
public class ExamSubjectIndex extends BaseAudit {

    @TableId(type = IdType.AUTO)
    private Long id;

    /** 0 单选 / 1 简答 / 2 判断 / 3 多选 / 4 填空 / 5 材料 */
    private Integer type;
    private Long categoryId;
    private Long subjectId;
    private Long parentId;
    private Integer sort;
}