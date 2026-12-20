package com.kexiaomiao.course.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableLogic;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.Data;

import java.time.LocalDateTime;

/** 课程班级（F8 / A2 / R2）：来自授课任务的教学班，学生凭 inviteCode 入班（仅限本行政班） */
@Data
@TableName("course_class")
public class CourseClass {

    @TableId(type = IdType.AUTO)
    private Long id;

    private Long courseId;
    private String className;
    private String inviteCode;
    /** R2：来源授课任务 id（一条授课最多 1 个教学班） */
    private Long teachingId;
    /** R2：行政班 id / 名称快照 */
    private Long cohortId;
    private String cohortName;
    /** R2：授课教师 id */
    private Long teacherId;
    /** 0 正常 / 1 已关闭 */
    private Integer status;

    private String creator;
    private LocalDateTime createTime;
    private String operator;
    private LocalDateTime updateTime;

    @TableLogic
    private Integer isDeleted;

    private String tenantCode;
}