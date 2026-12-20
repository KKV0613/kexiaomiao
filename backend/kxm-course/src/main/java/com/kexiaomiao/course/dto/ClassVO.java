package com.kexiaomiao.course.dto;

import lombok.Data;

import java.time.LocalDateTime;

/** 班级视图（教师端管理 + 入班返回） */
@Data
public class ClassVO {
    private Long id;
    private Long courseId;
    private String className;
    private String inviteCode;
    private Integer status;
    private Integer memberCount;
    private Long teachingId;
    private Long cohortId;
    private String cohortName;
    private Long teacherId;
    private String teacherName;
    private LocalDateTime createTime;
}