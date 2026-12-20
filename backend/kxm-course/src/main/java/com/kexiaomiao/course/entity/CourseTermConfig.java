package com.kexiaomiao.course.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.Data;

import java.time.LocalDate;
import java.time.LocalDateTime;

/** 学期起始日配置（R2.6）：用于「第几周 / 单双周 / 课前提醒」的周次推算 */
@Data
@TableName("course_term_config")
public class CourseTermConfig {

    @TableId(type = IdType.AUTO)
    private Long id;

    /** 学期，如 2026-2027-1 */
    private String term;

    /** 第 1 周内任意一天（按该日期所在周的周一作为第 1 周开始） */
    private LocalDate startDate;

    private String remark;

    private LocalDateTime createTime;

    private LocalDateTime updateTime;
}