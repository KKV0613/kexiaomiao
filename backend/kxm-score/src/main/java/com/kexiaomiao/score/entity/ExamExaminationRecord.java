package com.kexiaomiao.score.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.Data;
import lombok.EqualsAndHashCode;

/** 一次考试/练习的记录（一个学生一次作答 = 一条） */
@Data
@EqualsAndHashCode(callSuper = true)
@TableName("exam_examination_record")
public class ExamExaminationRecord extends BaseAudit {

    @TableId(type = IdType.AUTO)
    private Long id;

    private Long userId;
    private Integer type;
    private Long examinationId;
    private java.time.LocalDateTime startTime;
    private java.time.LocalDateTime endTime;
    private Integer score;
    private Integer correctNumber;
    private Integer inCorrectNumber;
    /** 0 未交卷 / 1 已交卷 */
    private Integer submitStatus;
}