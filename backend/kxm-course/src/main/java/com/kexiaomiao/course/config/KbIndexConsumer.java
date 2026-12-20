package com.kexiaomiao.course.config;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.kexiaomiao.course.service.KbIndexService;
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
 * kb.index 消费者（F4）：收到任务 → 调 Python 解析入库 → 写切片与状态。
 * 启动失败只降级不阻断服务（课件仍可上传，任务会停在 FAILED/QUEUED，可重建）。
 */
@Slf4j
@Component
public class KbIndexConsumer implements MessageListenerConcurrently, InitializingBean {

    private final KbIndexService kbIndexService;
    private final ObjectMapper objectMapper;
    private final String namesrv;
    private final String group;
    private final String topic;

    private volatile DefaultMQPushConsumer consumer;

    public KbIndexConsumer(KbIndexService kbIndexService,
                           ObjectMapper objectMapper,
                           @Value("${kxm.rocketmq.namesrv:192.168.100.128:9876}") String namesrv,
                           @Value("${kxm.rocketmq.kb-consumer-group:kxm-course-kb-consumer}") String group,
                           @Value("${kxm.rocketmq.kb-topic:kb_index}") String topic) {
        this.kbIndexService = kbIndexService;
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
            log.error("RocketMQ 消费者启动失败（课件入库暂不可用）：{}", e.getMessage());
        }
    }

    @Override
    public ConsumeConcurrentlyStatus consumeMessage(java.util.List<MessageExt> msgs,
                                                    org.apache.rocketmq.client.consumer.listener.ConsumeConcurrentlyContext context) {
        for (MessageExt msg : msgs) {
            try {
                String body = new String(msg.getBody(), StandardCharsets.UTF_8);
                JsonNode node = objectMapper.readTree(body);
                long taskId = node.path("taskId").asLong(0);
                if (taskId <= 0) {
                    log.warn("消息缺少 taskId，丢弃：{}", body);
                    continue;
                }
                kbIndexService.handle(taskId);
            } catch (Exception e) {
                log.error("消费 kb.index 失败，稍后重试 msgId={}", msg.getMsgId(), e);
                return ConsumeConcurrentlyStatus.RECONSUME_LATER;
            }
        }
        return ConsumeConcurrentlyStatus.CONSUME_SUCCESS;
    }

    @PreDestroy
    public void close() {
        if (consumer != null) {
            consumer.shutdown();
            consumer = null;
        }
    }
}
