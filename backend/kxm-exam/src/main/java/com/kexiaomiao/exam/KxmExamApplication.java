package com.kexiaomiao.exam;

import org.mybatis.spring.annotation.MapperScan;
import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.cloud.client.discovery.EnableDiscoveryClient;
import org.springframework.cloud.openfeign.EnableFeignClients;

@EnableDiscoveryClient
@EnableFeignClients(basePackages = "com.kexiaomiao.exam.client")
@MapperScan("com.kexiaomiao.exam.mapper")
@SpringBootApplication(scanBasePackages = "com.kexiaomiao")
public class KxmExamApplication {

    public static void main(String[] args) {
        SpringApplication.run(KxmExamApplication.class, args);
    }
}