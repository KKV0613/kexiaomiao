package com.kexiaomiao.exam.dto;

import lombok.Data;

import java.util.List;

/** 调系统服务内部接口发站内消息的请求体（字段与 /inner/message/send 对齐） */
@Data
public class MessageSendRequest {

    private String title;
    private String content;
    private Integer type;
    private String sender;
    private List<Long> receiverIds;
}