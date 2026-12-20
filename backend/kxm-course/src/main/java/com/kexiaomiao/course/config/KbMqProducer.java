package com.kexiaomiao.course.config;

import com.kexiaomiao.common.exception.BizException;
import jakarta.annotation.PreDestroy;
import lombok.extern.slf4j.Slf4j;
import org.apache.rocketmq.client.producer.DefaultMQProducer;
import org.apache.rocketmq.common.message.Message;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

import java.nio.charset.StandardCharsets;

/**
 * 课件向量化消息投递（topic kb.index）。
 * 用官方 remoting 客户端手工起 producer：rocketmq-spring-boot-starter 面向 Boot 2，
 * Boot 3 下自动配置会踩 jakarta 兼容问题（F1 已确认 broker 是 5.3.1 remoting 协议）。
 */
@Slf4j
@Component
public class KbMqProducer {

    private final String namesrv;
    private final String group;
    private DefaultMQProducer producer;

    public KbMqProducer(@Value("${kxm.rocketmq.namesrv:192.168.100.128:9876}") String namesrv,
                        @Value("${kxm.rocketmq.producer-group:kxm-course-kb-producer}") String group) {
        this.namesrv = namesrv;
        this.group = group;
    }

    private synchronized DefaultMQProducer ensureProducer() {
        if (producer != null) {
            return producer;
        }
        try {
            DefaultMQProducer p = new DefaultMQProducer(group);
            p.setNamesrvAddr(namesrv);
            p.setSendMsgTimeout(5000);
            p.setRetryTimesWhenSendFailed(1);
            p.start();
            producer = p;
            log.info("RocketMQ producer 就绪 namesrv={} group={}", namesrv, group);
        } catch (Exception e) {
            log.error("RocketMQ producer 启动失败：{}", e.getMessage());
            throw BizException.serviceUnavailable("消息队列暂不可用，课件已保存，可稍后重建");
        }
        return producer;
    }

    public void send(String topic, String body) {
        try {
            Message msg = new Message(topic, body.getBytes(StandardCharsets.UTF_8));
            ensureProducer().send(msg);
        } catch (BizException e) {
            throw e;
        } catch (Exception e) {
            // 发送失败后 producer 可能已失效，置空让下次重建
            reset();
            log.error("课件向量化消息发送失败：{}", e.getMessage());
            throw BizException.serviceUnavailable("消息队列暂不可用，课件已保存，可稍后重建");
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
