package com.kexiaomiao.course.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableLogic;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.Data;

import java.time.LocalDateTime;

@Data
@TableName("exam_course_chapter")
public class CourseChapter {

    @TableId(type = IdType.AUTO)
    private Long id;

    private String title;
    private Integer sort;
    private Long courseId;

    /** A1：章节学习目标 / 大纲说明 */
    private String chapterDesc;

    /** A1：章节难度标签 1 基础 / 2 进阶 / 3 挑战 */
    private Integer level;

    private String creator;
    private LocalDateTime createTime;
    private String operator;
    private LocalDateTime updateTime;

    @TableLogic
    private Integer isDeleted;

    private String tenantCode;
}