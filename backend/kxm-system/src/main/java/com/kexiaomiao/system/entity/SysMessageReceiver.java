package com.kexiaomiao.system.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.Data;

import java.time.LocalDateTime;

/** 站内消息的接收人（一条消息 × 每个接收人一行） */
@Data
@TableName("sys_message_receiver")
public class SysMessageReceiver {

    @TableId(type = IdType.AUTO)
    private Long id;

    private Long messageId;
    private Long receiverId;
    private Integer type;

    private String creator;
    private LocalDateTime createTime;
    private String operator;
    private LocalDateTime updateTime;
    private Integer isDeleted;
    private String tenantCode;
}