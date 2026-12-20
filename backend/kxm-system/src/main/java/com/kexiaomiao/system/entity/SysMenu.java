package com.kexiaomiao.system.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableField;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableLogic;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.Data;

import java.time.LocalDateTime;

@Data
@TableName("sys_menu")
public class SysMenu {

    @TableId(type = IdType.AUTO)
    private Long id;

    private String name;
    private String permission;
    private String path;
    private Long parentId;
    private String icon;
    private String sort;
    private String type;
    private String component;

    @TableField("is_ext")
    private Integer isExt;

    private Integer keepalive;
    private String remark;

    @TableLogic
    private Integer isDeleted;

    private String tenantCode;

    @TableField("hide_menu")
    private Integer hideMenu;

    private String redirect;
}