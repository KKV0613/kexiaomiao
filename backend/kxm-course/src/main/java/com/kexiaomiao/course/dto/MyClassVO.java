package com.kexiaomiao.course.dto;

import lombok.Data;

import java.time.LocalDateTime;

/** 学生"我的班级"视图 + 凭码入班返回 */
@Data
public class MyClassVO {
    private Long classId;
    private Long courseId;
    private String className;
    private String courseName;
    private String inviteCode;
    private String teacherName;
    private String cohortName;
    private LocalDateTime joinedAt;
}