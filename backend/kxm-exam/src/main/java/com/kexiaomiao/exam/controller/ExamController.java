package com.kexiaomiao.exam.controller;

import com.kexiaomiao.common.context.UserContext;
import com.kexiaomiao.common.web.Result;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.Map;

/**
 * P1 起在这里搬题库 / 试卷 / 作答 / 判分 / 错题本。
 * 今天先保证服务能起、能注册、能过网关，形成闭环。
 */
@RestController
@RequestMapping("/exam")
public class ExamController {

    @GetMapping("/ping")
    public Result<Map<String, Object>> ping() {
        return Result.ok(Map.of(
                "service", "kxm-exam",
                "status", "UP",
                "stage", "P1 待搬迁题库与组卷"
        ));
    }

    @GetMapping("/whoami")
    public Result<Map<String, Object>> whoami() {
        return Result.ok(Map.of(
                "userId", UserContext.userId(),
                "roles", UserContext.require().getRoles()
        ));
    }
}