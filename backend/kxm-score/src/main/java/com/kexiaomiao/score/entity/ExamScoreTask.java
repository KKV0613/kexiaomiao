package com.kexiaomiao.score.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.Data;
import lombok.EqualsAndHashCode;

/**
 * R5-2：主观题 AI 评分任务（状态机），一题一条（uk_answer 防重）。
 *
 * <p>status：0 待投递 / 1 评分中 / 2 AI 已评待复核 / 3 已完成 / 4 失败待重试
 * （retry_count 达到 3 的 status=4 视为终态失败，转人工阅卷）
 */
@Data
@EqualsAndHashCode(callSuper = true)
@TableName("exam_score_task")
public class ExamScoreTask extends BaseAudit {

    @TableId(type = IdType.AUTO)
    private Long id;

    private Long answerId;
    private Long examRecordId;
    private Long examId;
    private Long subjectId;
    private Long userId;
    private Integer status;
    /** 消息幂等键 */
    private String msgId;
    private Integer retryCount;
    private String lastError;
}