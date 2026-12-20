package com.kexiaomiao.course;

import org.mybatis.spring.annotation.MapperScan;
import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.cloud.client.discovery.EnableDiscoveryClient;
import org.springframework.cloud.openfeign.EnableFeignClients;
import org.springframework.scheduling.annotation.EnableScheduling;

@EnableDiscoveryClient
@EnableFeignClients(basePackages = "com.kexiaomiao.course.client")
@EnableScheduling
@MapperScan("com.kexiaomiao.course.mapper")
@SpringBootApplication(scanBasePackages = "com.kexiaomiao")
public class KxmCourseApplication {

    public static void main(String[] args) {
        SpringApplication.run(KxmCourseApplication.class, args);
    }
}