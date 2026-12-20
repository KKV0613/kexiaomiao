package com.kexiaomiao.course.dto;

import lombok.Data;

import java.time.LocalDateTime;
import java.util.List;

/** 排课展示对象（管理页 / 教师「我的授课」） */
@Data
public class TeachingVO {
    private Long id;
    private Long courseId;
    private String courseName;
    private Long teacherId;
    private String teacherName;
    private Long cohortId;
    private String cohortName;
    private String term;
    private String scheduleDesc;
    private List<TeachingSlot> slots;
    private Integer status;
    private Long classId;
    private LocalDateTime createTime;
}