package com.kexiaomiao.score.service;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.baomidou.mybatisplus.core.conditions.update.LambdaUpdateWrapper;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.kexiaomiao.score.config.ScoreAiClient;
import com.kexiaomiao.score.config.ScoreAiMqProducer;
import com.kexiaomiao.score.dto.QuestionVO;
import com.kexiaomiao.score.entity.ExamAnswer;
import com.kexiaomiao.score.entity.ExamScoreTask;
import com.kexiaomiao.score.mapper.ExamAnswerMapper;
import com.kexiaomiao.score.mapper.ExamScoreTaskMapper;
import com.kexiaomiao.score.support.QuestionType;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;

import java.time.LocalDateTime;
import java.util.List;
import java.util.Map;
import java.util.Objects;

/**
 * R5-2：主观题 AI 评分异步链路。
 *
 * <pre>
 * 交卷（事务提交后） → 投递 score_ai（status 0 待投递 → 1 评分中）
 *    → 消费者调 Python /v1/score → 回写 exam_answer.ai_*（grade_status 1 → 2 AI 已评待复核）
 *    → 任务 status → 2
 * 失败：status → 4 失败待重试，retry_count+1；补偿任务每 30s 重发；满 3 次仍未成功 → 终态，转人工阅卷
 * 卡死：status=1 超过 3 分钟未回写（消费端挂了）→ 补偿任务按失败处理并重发
 * 幂等：消息带 msgId；任务 status=2/3 直接跳过；答案回写只在 grade_status in (0,1) 时生效
 * </pre>
 */
@Slf4j
@Service
public class ScoreAiService {

    /** 最多尝试 3 次（首发 + 2 次重试），超过转人工阅卷 */
    public static final int MAX_RETRY = 3;
    /** 评分中任务超过该分钟数未回写视为卡死 */
    private static final int STUCK_MINUTES = 3;

    private final ExamScoreTaskMapper taskMapper;
    private final ExamAnswerMapper answerMapper;
    private final QuestionGateway questionGateway;
    private final ScoreAiClient aiClient;
    private final ScoreAiMqProducer producer;
    private final ObjectMapper om;
    private final String topic;

    public ScoreAiService(ExamScoreTaskMapper taskMapper,
                          ExamAnswerMapper answerMapper,
                          QuestionGateway questionGateway,
                          ScoreAiClient aiClient,
                          ScoreAiMqProducer producer,
                          ObjectMapper om,
                          @Value("${kxm.rocketmq.score-topic:score_ai}") String topic) {
        this.taskMapper = taskMapper;
        this.answerMapper = answerMapper;
        this.questionGateway = questionGateway;
        this.aiClient = aiClient;
        this.producer = producer;
        this.om = om;
        this.topic = topic;
    }

    /**
     * 事务提交后再投递（交卷 / 自动收卷）：避免消费者读到未提交数据，也不让 MQ 故障回滚交卷。
     * 没有事务上下文（如单元测试或直接从补偿任务调用）时立即投递。
     */
    public void dispatchAfterCommit(List<Long> taskIds) {
        if (taskIds == null || taskIds.isEmpty()) {
            return;
        }
        Runnable r = () -> {
            for (Long id : taskIds) {
                try {
                    tryDispatch(id);
                } catch (Exception e) {
                    log.warn("AI 评分任务投递异常 taskId={}：{}", id, e.getMessage());
                }
            }
        };
        if (TransactionSynchronizationManager.isSynchronizationActive()) {
            TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
                @Override
                public void afterCommit() {
                    r.run();
                }
            });
        } else {
            r.run();
        }
    }

    /**
     * 投递一条任务消息：只投 status in (0,4) 且未达重试上限的。
     *
     * <p>注意：投递成功后**不**把任务改成 1 —— 状态 1（评分中）由消费端原子抢占 0/4→1 时才写入。
     * 否则会出现"生产者先置 1、消费者后收到消息看到 1 以为是别人在评而跳过"的丢消息竞态。
     * 代价是消息在途期间（通常 <1s）补偿任务若恰好扫描会重投一条，消费端靠 0/4→1 的条件更新保证只评一次。
     */
    public boolean tryDispatch(Long taskId) {
        ExamScoreTask t = taskMapper.selectById(taskId);
        if (t == null) {
            return false;
        }
        Integer st = t.getStatus();
        if (st == null || !(st == 0 || st == 4)) {
            return false;
        }
        if (t.getRetryCount() != null && t.getRetryCount() >= MAX_RETRY) {
            return false;
        }
        String body;
        try {
            body = om.writeValueAsString(Map.of(
                    "taskId", t.getId(),
                    "msgId", t.getMsgId() == null ? "" : t.getMsgId()));
        } catch (Exception e) {
            log.warn("评分消息序列化失败 taskId={}：{}", taskId, e.getMessage());
            return false;
        }
        return producer.send(topic, body);
    }

    /** 消费端入口：处理一条 AI 评分任务（内部消化所有异常，失败记 retry_count 由补偿任务重派） */
    public void handleTaskMessage(Long taskId, String msgId) {
        ExamScoreTask task = taskMapper.selectById(taskId);
        if (task == null) {
            log.warn("评分任务不存在 taskId={}", taskId);
            return;
        }
        if (!Objects.equals(task.getMsgId(), msgId)) {
            log.info("忽略过期评分消息 taskId={} msgId={}", taskId, msgId);
            return;
        }
        Integer st = task.getStatus();
        // 2 已评 / 3 已完成：幂等；1 已有消费者在处理；4 且重试耗尽：终态
        if (st == null || st == 1 || st == 2 || st == 3) {
            return;
        }
        if (st == 4 && task.getRetryCount() != null && task.getRetryCount() >= MAX_RETRY) {
            return;
        }
        // 抢占：0/4 -> 1（条件更新原子执行，同一消息被并发消费也只有一个能拿到）
        int claimed = taskMapper.update(null, new LambdaUpdateWrapper<ExamScoreTask>()
                .eq(ExamScoreTask::getId, taskId)
                .in(ExamScoreTask::getStatus, 0, 4)
                .set(ExamScoreTask::getStatus, 1));
        if (claimed == 0) {
            return;
        }
        try {
            doScore(task);
        } catch (Exception e) {
            onFailure(task, e.getMessage());
        }
    }

    private void doScore(ExamScoreTask task) throws Exception {
        ExamAnswer answer = answerMapper.selectById(task.getAnswerId());
        if (answer == null) {
            throw new IllegalStateException("答题记录不存在 answerId=" + task.getAnswerId());
        }
        if (answer.getGradeStatus() != null && answer.getGradeStatus() == 3) {
            // 已被教师终评：任务直接完成，不再调用 AI
            finishTask(task.getId(), 3);
            return;
        }
        if (answer.getGradeStatus() != null && answer.getGradeStatus() == 2) {
            // 已有 AI 结果（例如消息重投）：直接置已完成
            finishTask(task.getId(), 2);
            return;
        }
        String studentAnswer = answer.getAnswer();
        if (studentAnswer == null || studentAnswer.isBlank()) {
            throw new IllegalStateException("学生答案为空，无需 AI 评分");
        }
        QuestionVO q = questionGateway.get(QuestionType.SHORT_ANSWER, task.getSubjectId());
        if (q == null) {
            throw new IllegalStateException("题目不存在 subjectId=" + task.getSubjectId());
        }
        String reference = q.getAnswer();
        String stem = q.getSubjectName();
        if (stem == null || stem.isBlank() || reference == null || reference.isBlank()) {
            throw new IllegalStateException("题目缺少题干或参考答案，转人工阅卷");
        }
        int full = q.getScore() == null || q.getScore() <= 0 ? 10 : q.getScore();

        JsonNode resp = aiClient.score(stem, reference, studentAnswer, full);
        int code = resp.path("code").asInt(-1);
        if (code != 200) {
            throw new IllegalStateException("AI 评分失败：" + resp.path("msg").asText("未知错误"));
        }
        JsonNode data = resp.path("data");
        JsonNode scoreNode = data.path("score");
        if (scoreNode.isMissingNode() || scoreNode.isNull()) {
            throw new IllegalStateException("AI 评分返回缺少分数");
        }
        // 分数兜底：夹在 [0, 满分] 并四舍五入取整
        boolean invalid = data.path("invalid").asBoolean(false);
        double raw = invalid ? 0.0 : Math.max(0.0, Math.min(full, scoreNode.asDouble()));
        int aiScore = (int) Math.round(raw);
        // R5-4：ai_dimensions 统一存富结构（维度 + 踩分点 + 置信度 + 是否无效 + 评分版本）
        com.fasterxml.jackson.databind.node.ObjectNode wrap = om.createObjectNode();
        JsonNode dimsNode = data.path("dimensions");
        if (dimsNode.isObject() && !dimsNode.isEmpty()) {
            wrap.set("dimensions", dimsNode);
        }
        if (data.has("key_points")) {
            wrap.set("key_points", data.get("key_points"));
        }
        wrap.put("confidence", data.path("confidence").asText("medium"));
        wrap.put("invalid", invalid);
        if (data.hasNonNull("invalid_reason")) {
            wrap.put("invalid_reason", data.path("invalid_reason").asText(""));
        }
        wrap.put("rubric_version", data.path("rubric_version").asText("r5-4-rubric-v1"));
        if (data.has("score_runs")) {
            wrap.set("score_runs", data.get("score_runs"));
        }
        if (data.has("disagreement")) {
            wrap.set("disagreement", data.get("disagreement"));
        }
        String dims = om.writeValueAsString(wrap);
        String comment = truncate(data.path("comment").asText(""), 1000);
        String suggestion = truncate(data.path("suggestion").asText(""), 1000);

        // 回写 AI 结果：仅当答案尚未终评/尚未有 AI 分（grade_status in 0,1）
        int updated = answerMapper.update(null, new LambdaUpdateWrapper<ExamAnswer>()
                .eq(ExamAnswer::getId, answer.getId())
                .in(ExamAnswer::getGradeStatus, 0, 1)
                .set(ExamAnswer::getGradeStatus, 2)
                .set(ExamAnswer::getAiScore, aiScore)
                .set(ExamAnswer::getAiDimensions, dims)
                .set(ExamAnswer::getAiComment, comment.isEmpty() ? null : comment)
                .set(ExamAnswer::getAiSuggestion, suggestion.isEmpty() ? null : suggestion));
        finishTask(task.getId(), updated > 0 ? 2 : 3);
        log.info("主观题 AI 评分完成 taskId={} answerId={} aiScore={}/{}", task.getId(), answer.getId(), aiScore, full);
    }

    /** 任务从"评分中"收口到 2/3（条件更新，防止覆盖已被别处改掉的终态） */
    private void finishTask(Long taskId, int status) {
        taskMapper.update(null, new LambdaUpdateWrapper<ExamScoreTask>()
                .eq(ExamScoreTask::getId, taskId)
                .eq(ExamScoreTask::getStatus, 1)
                .set(ExamScoreTask::getStatus, status)
                .set(ExamScoreTask::getLastError, null));
    }

    /** 失败：status 1 → 4，retry_count+1；达到上限则终态并把答案转回"待评分"（人工阅卷兜底） */
    private void onFailure(ExamScoreTask task, String message) {
        int retry = (task.getRetryCount() == null ? 0 : task.getRetryCount()) + 1;
        String err = truncate(message == null ? "未知错误" : message, 480);
        int updated = taskMapper.update(null, new LambdaUpdateWrapper<ExamScoreTask>()
                .eq(ExamScoreTask::getId, task.getId())
                .eq(ExamScoreTask::getStatus, 1)
                .set(ExamScoreTask::getStatus, 4)
                .set(ExamScoreTask::getRetryCount, retry)
                .set(ExamScoreTask::getLastError, err));
        if (updated == 0) {
            return;
        }
        if (retry >= MAX_RETRY) {
            answerMapper.update(null, new LambdaUpdateWrapper<ExamAnswer>()
                    .eq(ExamAnswer::getId, task.getAnswerId())
                    .in(ExamAnswer::getGradeStatus, 0, 1)
                    .set(ExamAnswer::getGradeStatus, 0));
            log.error("主观题 AI 评分重试 {} 次仍失败，转人工阅卷 taskId={} answerId={}：{}",
                    retry, task.getId(), task.getAnswerId(), err);
        } else {
            log.warn("主观题 AI 评分失败（第 {}/{} 次），等待补偿重试 taskId={}：{}",
                    retry, MAX_RETRY, task.getId(), err);
        }
    }

    /**
     * 补偿任务（每 30s）：
     * 1) 评分中超时（>3 分钟未回写）→ 按失败处理（重试次数+1，超限转人工）；
     * 2) 待投递 (0) 与失败待重试 (4 且 retry<3) → 重投 MQ。
     */
    @Scheduled(fixedDelay = 30_000, initialDelay = 20_000)
    public void compensate() {
        try {
            LocalDateTime cutoff = LocalDateTime.now().minusMinutes(STUCK_MINUTES);
            List<ExamScoreTask> stuck = taskMapper.selectList(new LambdaQueryWrapper<ExamScoreTask>()
                    .eq(ExamScoreTask::getStatus, 1)
                    .lt(ExamScoreTask::getUpdateTime, cutoff));
            for (ExamScoreTask t : stuck) {
                int retry = (t.getRetryCount() == null ? 0 : t.getRetryCount()) + 1;
                int updated = taskMapper.update(null, new LambdaUpdateWrapper<ExamScoreTask>()
                        .eq(ExamScoreTask::getId, t.getId())
                        .eq(ExamScoreTask::getStatus, 1)
                        .set(ExamScoreTask::getStatus, 4)
                        .set(ExamScoreTask::getRetryCount, retry)
                        .set(ExamScoreTask::getLastError, "评分超时（超过 " + STUCK_MINUTES + " 分钟未回写），自动重试"));
                if (updated == 0) {
                    continue;
                }
                if (retry >= MAX_RETRY) {
                    answerMapper.update(null, new LambdaUpdateWrapper<ExamAnswer>()
                            .eq(ExamAnswer::getId, t.getAnswerId())
                            .in(ExamAnswer::getGradeStatus, 0, 1)
                            .set(ExamAnswer::getGradeStatus, 0));
                    log.error("主观题 AI 评分超时且重试耗尽，转人工阅卷 taskId={}", t.getId());
                } else {
                    log.warn("主观题 AI 评分超时，已重置待重发 taskId={}（第 {}/{} 次）", t.getId(), retry, MAX_RETRY);
                }
            }

            List<ExamScoreTask> pending = taskMapper.selectList(new LambdaQueryWrapper<ExamScoreTask>()
                    .and(w -> w.eq(ExamScoreTask::getStatus, 0)
                            .or(x -> x.eq(ExamScoreTask::getStatus, 4)
                                    .lt(ExamScoreTask::getRetryCount, MAX_RETRY)))
                    .orderByAsc(ExamScoreTask::getId)
                    .last("limit 50"));
            for (ExamScoreTask t : pending) {
                try {
                    tryDispatch(t.getId());
                } catch (Exception e) {
                    log.warn("补偿投递评分任务失败 taskId={}：{}", t.getId(), e.getMessage());
                }
            }
        } catch (Exception e) {
            log.warn("AI 评分补偿扫描异常：{}", e.getMessage());
        }
    }

    private static String truncate(String s, int max) {
        if (s == null) {
            return "";
        }
        String t = s.trim();
        return t.length() <= max ? t : t.substring(0, max);
    }
}