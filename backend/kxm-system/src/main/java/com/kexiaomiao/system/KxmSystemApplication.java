package com.kexiaomiao.system;

import org.mybatis.spring.annotation.MapperScan;
import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.cloud.client.discovery.EnableDiscoveryClient;

@EnableDiscoveryClient
@MapperScan("com.kexiaomiao.system.mapper")
@SpringBootApplication(scanBasePackages = "com.kexiaomiao")
public class KxmSystemApplication {

    public static void main(String[] args) {
        SpringApplication.run(KxmSystemApplication.class, args);
    }
}