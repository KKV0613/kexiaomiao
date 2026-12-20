package com.kexiaomiao.exam.dto;

import lombok.Data;

/** 课程服务内部接口返回的班级简要信息 */
@Data
public class ClassInnerDTO {

    private Long id;
    private Long courseId;
    private String className;
    private Integer status;
    /** R3：授课教师 id */
    private Long teacherId;
    /** R3：班级人数 */
    private Integer memberCount;
    private Long teachingId;
    private Long cohortId;
    private String cohortName;
}