package com.kexiaomiao.score.config;

import jakarta.annotation.PreDestroy;
import lombok.extern.slf4j.Slf4j;
import org.apache.rocketmq.client.producer.DefaultMQProducer;
import org.apache.rocketmq.common.message.Message;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

import java.nio.charset.StandardCharsets;

/**
 * R5-2：主观题 AI 评分消息投递（topic score_ai）。
 *
 * <p>与 kxm-course 的 KbMqProducer 同理，用官方 remoting 客户端手工起 producer
 * （rocketmq-spring-boot-starter 面向 Boot 2，Boot 3 下自动配置会踩 jakarta 兼容问题）。
 *
 * <p>和课件入库的区别：交卷判分不能被 MQ 拖垮，所以发送失败**不抛异常**，返回 false；
 * 任务留在 status=0（待投递），由补偿定时任务重发。
 */
@Slf4j
@Component
public class ScoreAiMqProducer {

    private final String namesrv;
    private final String group;
    private DefaultMQProducer producer;

    public ScoreAiMqProducer(@Value("${kxm.rocketmq.namesrv:192.168.100.128:9876}") String namesrv,
                             @Value("${kxm.rocketmq.score-producer-group:kxm-score-ai-producer}") String group) {
        this.namesrv = namesrv;
        this.group = group;
    }

    private synchronized DefaultMQProducer ensureProducer() throws Exception {
        if (producer != null) {
            return producer;
        }
        DefaultMQProducer p = new DefaultMQProducer(group);
        p.setNamesrvAddr(namesrv);
        p.setSendMsgTimeout(5000);
        p.setRetryTimesWhenSendFailed(1);
        p.start();
        producer = p;
        log.info("RocketMQ producer 就绪 namesrv={} group={}", namesrv, group);
        return producer;
    }

    /** 发送一条消息；成功 true，失败 false（失败不抛异常，交由补偿任务重发） */
    public boolean send(String topic, String body) {
        try {
            Message msg = new Message(topic, body.getBytes(StandardCharsets.UTF_8));
            ensureProducer().send(msg);
            return true;
        } catch (Exception e) {
            reset();
            log.warn("AI 评分消息发送失败 topic={}：{}", topic, e.getMessage());
            return false;
        }
    }

    private synchronized void reset() {
        if (producer != null) {
            try {
                producer.shutdown();
            } catch (Exception ignored) {
                // 已断开就不用再管
            }
            producer = null;
        }
    }

    @PreDestroy
    public void close() {
        reset();
    }
}