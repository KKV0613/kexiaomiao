package com.kexiaomiao.course.dto;

import lombok.Data;

import java.util.List;

/** 调系统服务 /inner/message/send 发站内消息的请求体 */
@Data
public class MessageSendRequest {

    private String title;
    private String content;
    private Integer type;
    private String sender;
    private List<Long> receiverIds;
}