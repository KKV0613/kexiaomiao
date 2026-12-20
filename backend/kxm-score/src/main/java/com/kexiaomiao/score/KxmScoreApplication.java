package com.kexiaomiao.score;

import org.mybatis.spring.annotation.MapperScan;
import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.cloud.client.discovery.EnableDiscoveryClient;
import org.springframework.cloud.openfeign.EnableFeignClients;
import org.springframework.scheduling.annotation.EnableScheduling;

/**
 * 成绩服务（:9006）：作答、自动保存、交卷判分、成绩册、答卷复盘。
 *
 * 依赖方向：score → exam（取试卷元数据）+ question（取题目与标准答案）。
 * 反向依赖不存在：exam 不知道 score 的存在，question 也不知道谁在调它。
 */
@SpringBootApplication(scanBasePackages = {"com.kexiaomiao.score", "com.kexiaomiao.common"})
@EnableDiscoveryClient
@EnableFeignClients(basePackages = "com.kexiaomiao.score.client")
@EnableScheduling
@MapperScan("com.kexiaomiao.score.mapper")
public class KxmScoreApplication {

    public static void main(String[] args) {
        SpringApplication.run(KxmScoreApplication.class, args);
    }
}