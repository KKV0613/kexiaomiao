package com.kexiaomiao.system.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableLogic;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.Data;

import java.time.LocalDateTime;

@Data
@TableName("sys_user")
public class SysUser {

    @TableId(type = IdType.AUTO)
    private Long id;

    private String name;
    private String phone;
    private Long avatarId;
    private String email;
    private Integer status;
    private Integer gender;
    private Long deptId;
    private String userDesc;
    private LocalDateTime loginTime;
    private String signature;
    /** 所属行政班（R1）：sys_cohort.id，空=未分班 */
    private Long cohortId;
    /** 所属学院（教师，R2） */
    private String college;
    private String creator;
    private LocalDateTime createTime;
    private String operator;
    private LocalDateTime updateTime;

    @TableLogic
    private Integer isDeleted;

    private String tenantCode;
}