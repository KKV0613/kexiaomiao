package com.kexiaomiao.question.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.Data;
import lombok.EqualsAndHashCode;

/** 题目分类（知识点目录） */
@Data
@EqualsAndHashCode(callSuper = true)
@TableName("exam_subject_category")
public class ExamSubjectCategory extends BaseAudit {

    @TableId(type = IdType.AUTO)
    private Long id;

    private String categoryName;
    private String categoryDesc;
    private Long parentId;
    private Integer sort;
    /** 与题目 type 一致：0 单选 / 1 简答 / 2 判断 / 3 多选 / 4 填空 */
    private Integer type;
    private Integer status;
}