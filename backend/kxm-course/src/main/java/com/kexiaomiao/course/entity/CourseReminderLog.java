package com.kexiaomiao.course.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.Data;

import java.time.LocalDate;
import java.time.LocalDateTime;

/** 课前提醒发送记录（去重）：同一「授课 × 星期+节次 × 日期」只提醒一次 */
@Data
@TableName("course_reminder_log")
public class CourseReminderLog {

    @TableId(type = IdType.AUTO)
    private Long id;

    private Long teachingId;
    /** 星期-节次，如 3-1-2 */
    private String slotKey;
    private LocalDate remindDate;
    private String courseName;
    private String cohortName;
    private Integer receiverCount;
    private LocalDateTime createTime;
}