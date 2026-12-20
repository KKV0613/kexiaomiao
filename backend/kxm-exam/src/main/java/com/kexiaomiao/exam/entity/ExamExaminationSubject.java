package com.kexiaomiao.exam.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.Data;
import lombok.EqualsAndHashCode;

/** 试卷-题目关联 */
@Data
@EqualsAndHashCode(callSuper = true)
@TableName("exam_examination_subject")
public class ExamExaminationSubject extends BaseAudit {

    @TableId(type = IdType.AUTO)
    private Long id;

    private Long examinationId;
    /** 题目 id（在对应题型表内唯一） */
    private Long subjectId;
    /**
     * 题型 0 单选 / 1 简答 / 2 判断 / 3 多选 / 4 填空。
     * 底座靠"雪花 ID 全局唯一"隐含题型，改自增后必须显式存，否则不同题型 id 撞车。
     */
    private Integer subjectType;
    private Integer sort;
}