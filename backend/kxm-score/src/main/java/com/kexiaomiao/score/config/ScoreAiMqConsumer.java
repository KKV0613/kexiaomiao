package com.kexiaomiao.score.config;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.kexiaomiao.score.service.ScoreAiService;
import jakarta.annotation.PreDestroy;
import lombok.extern.slf4j.Slf4j;
import org.apache.rocketmq.client.consumer.DefaultMQPushConsumer;
import org.apache.rocketmq.client.consumer.listener.ConsumeConcurrentlyStatus;
import org.apache.rocketmq.client.consumer.listener.MessageListenerConcurrently;
import org.apache.rocketmq.common.message.MessageExt;
import org.springframework.beans.factory.InitializingBean;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

import java.nio.charset.StandardCharsets;

/**
 * R5-2：score_ai 消费者。收到任务 → ScoreAiService 调 Python /v1/score → 回写 AI 分/评语/建议。
 *
 * <p>启动失败只降级不阻断成绩服务（交卷仍可用，任务停在待投递，MQ 恢复后补偿任务重发）。
 * 消息处理内部已消化所有异常并落 retry_count，这里统一回 SUCCESS，避免 broker 重投与我们自己的重试双轨打架。
 */
@Slf4j
@Component
public class ScoreAiMqConsumer implements MessageListenerConcurrently, InitializingBean {

    private final ScoreAiService scoreAiService;
    private final ObjectMapper objectMapper;
    private final String namesrv;
    private final String group;
    private final String topic;

    private volatile DefaultMQPushConsumer consumer;

    public ScoreAiMqConsumer(ScoreAiService scoreAiService,
                             ObjectMapper objectMapper,
                             @Value("${kxm.rocketmq.namesrv:192.168.100.128:9876}") String namesrv,
                             @Value("${kxm.rocketmq.score-consumer-group:kxm-score-ai-consumer}") String group,
                             @Value("${kxm.rocketmq.score-topic:score_ai}") String topic) {
        this.scoreAiService = scoreAiService;
        this.objectMapper = objectMapper;
        this.namesrv = namesrv;
        this.group = group;
        this.topic = topic;
    }

    @Override
    public void afterPropertiesSet() {
        try {
            DefaultMQPushConsumer c = new DefaultMQPushConsumer(group);
            c.setNamesrvAddr(namesrv);
            c.subscribe(topic, "*");
            c.setConsumeMessageBatchMaxSize(1);
            c.setConsumeThreadMin(2);
            c.setConsumeThreadMax(4);
            c.registerMessageListener(this);
            c.start();
            this.consumer = c;
            log.info("RocketMQ 消费者就绪 namesrv={} topic={} group={}", namesrv, topic, group);
        } catch (Exception e) {
            log.error("RocketMQ 消费者启动失败（AI 评分暂不可用，任务会留在待投递由补偿任务重发）：{}", e.getMessage());
        }
    }

    @Override
    public ConsumeConcurrentlyStatus consumeMessage(java.util.List<MessageExt> msgs,
                                                    org.apache.rocketmq.client.consumer.listener.ConsumeConcurrentlyContext context) {
        for (MessageExt msg : msgs) {
            try {
                String body = new String(msg.getBody(), StandardCharsets.UTF_8);
                JsonNode node = objectMapper.readTree(body);
                Long taskId = node.path("taskId").isMissingNode() || node.path("taskId").isNull()
                        ? null : node.path("taskId").asLong();
                String msgId = node.path("msgId").asText("");
                if (taskId == null) {
                    log.warn("score_ai 消息缺少 taskId，丢弃：{}", body);
                    continue;
                }
                scoreAiService.handleTaskMessage(taskId, msgId);
            } catch (Exception e) {
                // 消息体无法解析等毒消息：记录后丢弃，避免无限重投
                log.error("score_ai 消息处理异常（已丢弃）：{}", e.getMessage());
            }
        }
        return ConsumeConcurrentlyStatus.CONSUME_SUCCESS;
    }

    @PreDestroy
    public void close() {
        DefaultMQPushConsumer c = consumer;
        if (c != null) {
            try {
                c.shutdown();
            } catch (Exception ignored) {
                // 关闭失败不影响进程退出
            }
        }
    }
}