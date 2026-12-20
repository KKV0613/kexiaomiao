package com.kexiaomiao.course.client;

import com.kexiaomiao.common.web.Result;
import com.kexiaomiao.course.dto.MessageSendRequest;
import org.springframework.cloud.openfeign.FeignClient;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;

/** 调用系统服务（kxm-system）内部接口发站内消息（contextId 与 SystemCohortClient 区分，避免 Feign 同名冲突） */
@FeignClient(name = "kxm-system", path = "/inner/message", contextId = "systemMessageClient")
public interface MessageClient {

    @PostMapping("/send")
    Result<Integer> send(@RequestBody MessageSendRequest req);
}