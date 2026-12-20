package com.kexiaomiao.course.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableLogic;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.Data;

import java.time.LocalDateTime;

@Data
@TableName("exam_course")
public class Course {

    @TableId(type = IdType.AUTO)
    private Long id;

    private String courseName;
    private String college;
    private String major;
    private String teacher;
    private String courseDescription;

    private String creator;
    private LocalDateTime createTime;
    private String operator;
    private LocalDateTime updateTime;

    /** F4：课程归属教师用户 ID。teacher 是显示姓名（可空），权限判定只认 ownerId；为空时回退 creator */
    private Long ownerId;

    @TableLogic
    private Integer isDeleted;

    private String tenantCode;

    private Long imageId;
    private String cateName;
    private String tags;
    private Integer chargeType;
    private Double chargePrice;
    private Integer level;
    private String simpleDesc;
    private Integer sort;
    private Integer courseStatus;
    private Long attachId;
    private Integer accessType;
    private String imageUrl;
}