package com.kexiaomiao.course.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableLogic;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.Data;

import java.time.LocalDateTime;

/** 选课/入班关系（底座 exam_course_member）。F4 用它判定"学生能否看这门课的课件"。 */
@Data
@TableName("exam_course_member")
public class CourseMember {

    @TableId(type = IdType.AUTO)
    private Long id;

    private Long courseId;
    private Long userId;

    private String creator;
    private LocalDateTime createTime;
    private String operator;
    private LocalDateTime updateTime;

    @TableLogic
    private Integer isDeleted;

    private String tenantCode;
}
