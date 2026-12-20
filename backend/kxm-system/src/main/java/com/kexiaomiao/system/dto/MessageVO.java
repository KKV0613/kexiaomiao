package com.kexiaomiao.system.dto;

import lombok.Data;

import java.time.LocalDateTime;

/** 站内消息视图（当前登录用户视角，带 read 标记） */
@Data
public class MessageVO {

    /** 消息 id（标已读用） */
    private Long id;
    private String title;
    private String content;
    private Integer type;
    private String sender;
    private LocalDateTime createTime;
    private Boolean read;
}