package com.kexiaomiao.system.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import lombok.Data;

import java.util.List;

/** 服务间内部接口：给一批用户发站内消息（发件人/内容由调用方业务决定） */
@Data
public class SendMessageRequest {

    @NotBlank(message = "消息标题不能为空")
    @Size(max = 200, message = "消息标题不能超过 200 个字符")
    private String title;

    @NotBlank(message = "消息内容不能为空")
    @Size(max = 250, message = "消息内容不能超过 250 个字符")
    private String content;

    /** 0 系统通知 / 1 测验通知 */
    private Integer type;

    @Size(max = 64, message = "发送人不能超过 64 个字符")
    private String sender;

    private List<Long> receiverIds;
}