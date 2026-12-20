package com.kexiaomiao.score.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.Data;
import lombok.EqualsAndHashCode;

/** 一次作答里的一道题的答案 */
@Data
@EqualsAndHashCode(callSuper = true)
@TableName("exam_answer")
public class ExamAnswer extends BaseAudit {

    @TableId(type = IdType.AUTO)
    private Long id;

    private Long examRecordId;
    private Long subjectId;
    private Integer type;
    private String answer;
    private Integer answerType;
    private Integer score;
    /** 0 待判 / 1 已判 */
    private Integer markStatus;
    private java.time.LocalDateTime startTime;
    private java.time.LocalDateTime endTime;
}