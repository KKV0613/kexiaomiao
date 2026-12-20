package com.kexiaomiao.question.entity;

import com.baomidou.mybatisplus.annotation.FieldFill;
import com.baomidou.mybatisplus.annotation.TableField;
import com.baomidou.mybatisplus.annotation.TableLogic;
import lombok.Data;

import java.time.LocalDateTime;

/**
 * 底座公共审计字段（与 sg-exam 的 BaseEntity 对齐）。
 * 继承字段同样会被 MyBatis-Plus 映射，@TableLogic 也生效。
 */
@Data
public abstract class BaseAudit {

    private String creator;

    @TableField(fill = FieldFill.INSERT)
    private LocalDateTime createTime;

    private String operator;

    @TableField(fill = FieldFill.INSERT_UPDATE)
    private LocalDateTime updateTime;

    @TableLogic
    private Integer isDeleted;

    private String tenantCode;
}