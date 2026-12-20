package com.kexiaomiao.system.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.Data;

import java.time.LocalDateTime;

/** 站内消息已读记录：存在一行 = 该接收人已读（幂等） */
@Data
@TableName("sys_message_read")
public class SysMessageRead {

    @TableId(type = IdType.AUTO)
    private Long id;

    private Long messageId;
    private Long receiverId;

    private String creator;
    private LocalDateTime createTime;
    private String operator;
    private LocalDateTime updateTime;
    private Integer isDeleted;
    private String tenantCode;
}