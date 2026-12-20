package com.kexiaomiao.question;

import org.mybatis.spring.annotation.MapperScan;
import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.cloud.client.discovery.EnableDiscoveryClient;
import org.springframework.cloud.openfeign.EnableFeignClients;

/**
 * 题库服务（:9005）。
 *
 * 拆分理由（对应任务书"用户 / 课程 / 题库 / 测验 / 成绩"五个业务微服务）：
 * 题库被「组卷（exam）」和「AI 评分参考标准答案（score）」两边都要读，
 * 放在测验服务里会导致成绩服务跨库直连题库表，拆出来才能只通过接口访问。
 */
@SpringBootApplication(scanBasePackages = {"com.kexiaomiao.question", "com.kexiaomiao.common"})
@EnableDiscoveryClient
@EnableFeignClients(basePackages = "com.kexiaomiao.question.client")
@MapperScan("com.kexiaomiao.question.mapper")
public class KxmQuestionApplication {

    public static void main(String[] args) {
        SpringApplication.run(KxmQuestionApplication.class, args);
    }
}