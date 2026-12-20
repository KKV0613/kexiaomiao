package com.kexiaomiao.system.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableLogic;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.Data;

import java.time.LocalDateTime;

/** 行政班（R1 教务基础）：如「23级软件技术3班」，一排课/分班都挂在它上面 */
@Data
@TableName("sys_cohort")
public class SysCohort {

    @TableId(type = IdType.AUTO)
    private Long id;

    private String cohortName;
    private String grade;
    private String major;
    private String college;
    private String remark;
    /** 0 正常 1 停用 */
    private Integer status;

    private String creator;
    private LocalDateTime createTime;
    private String operator;
    private LocalDateTime updateTime;

    @TableLogic
    private Integer isDeleted;

    private String tenantCode;
}