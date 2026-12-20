package com.kexiaomiao.score.client;

import com.kexiaomiao.common.web.Result;
import com.kexiaomiao.score.dto.MessageSendRequest;
import org.springframework.cloud.openfeign.FeignClient;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;

/** 调用系统服务（kxm-system）的内部接口发站内消息 */
@FeignClient(name = "kxm-system", path = "/inner/message", contextId = "scoreMessageClient")
public interface MessageClient {

    @PostMapping("/send")
    Result<Integer> send(@RequestBody MessageSendRequest req);
}