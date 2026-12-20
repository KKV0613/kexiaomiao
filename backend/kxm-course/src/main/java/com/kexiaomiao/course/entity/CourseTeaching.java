package com.kexiaomiao.course.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableLogic;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.Data;

import java.time.LocalDateTime;

/** 排课/授课任务（R1+R2）：某课程 × 某教师 × 某行政班 × 学期；教师决定是否据此开 1 个教学班（classId） */
@Data
@TableName("course_teaching")
public class CourseTeaching {

    @TableId(type = IdType.AUTO)
    private Long id;

    private Long courseId;
    private String courseName;
    private Long teacherId;
    private String teacherName;
    private Long cohortId;
    private String cohortName;
    private String term;
    private String scheduleDesc;
    /** R2：多时间段 JSON 数组 */
    private String slotsJson;
    /** 0 未开班 / 1 已开班 */
    private Integer status;
    /** 已开的教学班 id（R2：一条授课最多 1 个教学班） */
    private Long classId;

    private String creator;
    private LocalDateTime createTime;
    private String operator;
    private LocalDateTime updateTime;

    @TableLogic
    private Integer isDeleted;

    private String tenantCode;
}