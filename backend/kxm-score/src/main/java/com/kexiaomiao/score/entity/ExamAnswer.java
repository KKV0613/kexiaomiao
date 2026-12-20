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
    /** R5-2：AI 建议分（主观题） */
    private Integer aiScore;
    /** R5-2：AI 维度分明细 JSON（知识准确/逻辑完整/表达规范） */
    private String aiDimensions;
    /** R5-2：AI 评语 */
    private String aiComment;
    /** R5-2：AI 改进建议 */
    private String aiSuggestion;
    /** R5-3：教师终评分（提交终评时同步写回 score） */
    private Integer teacherScore;
    /** R5-3：教师评语 */
    private String teacherComment;
    /** R5-2 主观题批阅状态：0 待评分 / 1 AI 评分中 / 2 AI 已评待复核 / 3 已批完 */
    private Integer gradeStatus;
    private java.time.LocalDateTime startTime;
    private java.time.LocalDateTime endTime;
}