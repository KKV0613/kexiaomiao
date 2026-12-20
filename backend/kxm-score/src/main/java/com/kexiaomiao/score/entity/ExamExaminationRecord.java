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
    /** R5-2 整卷批阅状态：0 已批完 / 1 有主观题待批 */
    private Integer gradingStatus;
    /** R5-2 客观题合计分 */
    private Integer objectiveScore;
    /** R5-2 主观题合计分（教师终评后回写） */
    private Integer subjectiveScore;
}