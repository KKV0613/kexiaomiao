package com.kexiaomiao.system.dto;

import lombok.Data;

/** 学生（学生管理页用）：带学号、状态、所属行政班 */
@Data
public class StudentVO {
    private Long userId;
    private String identifier;
    private String name;
    private String phone;
    private String email;
    private Integer status;
    private Long cohortId;
    private String cohortName;
    private String grade;
    private String major;
    private String college;
}