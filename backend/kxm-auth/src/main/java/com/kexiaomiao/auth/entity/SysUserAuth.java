package com.kexiaomiao.auth.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableLogic;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.Data;

@Data
@TableName("sys_user_auths")
public class SysUserAuth {

    @TableId(type = IdType.AUTO)
    private Long id;

    private Long userId;

    /** 1=用户名，2=手机号，3=邮箱，其它=第三方 */
    private Integer identityType;

    private String identifier;
    private String credential;
    private String creator;
    private java.time.LocalDateTime createTime;
    private String operator;
    private java.time.LocalDateTime updateTime;

    @TableLogic
    private Integer isDeleted;

    private String tenantCode;
}