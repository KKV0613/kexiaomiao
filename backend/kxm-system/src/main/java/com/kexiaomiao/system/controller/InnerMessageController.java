package com.kexiaomiao.system.controller;

import com.kexiaomiao.common.web.Result;
import com.kexiaomiao.system.dto.SendMessageRequest;
import com.kexiaomiao.system.service.MessageService;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/**
 * 服务间内部接口：只给 kxm-exam 等内部服务调用（/inner/** 不经网关暴露）。
 * 按班发布试卷后，由 kxm-exam 调这里给班级成员发站内通知。
 */
@RestController
@RequestMapping("/inner/message")
@RequiredArgsConstructor
public class InnerMessageController {

    private final MessageService messageService;

    @PostMapping("/send")
    public Result<Integer> send(@Valid @RequestBody SendMessageRequest request) {
        return Result.ok(messageService.send(request));
    }
}