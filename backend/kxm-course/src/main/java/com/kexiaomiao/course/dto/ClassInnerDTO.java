package com.kexiaomiao.course.dto;

import lombok.Data;

/** 服务间内部接口：班级简要信息（给 kxm-exam 按班发布/校验用，不经网关暴露） */
@Data
public class ClassInnerDTO {

    private Long id;
    private Long courseId;
    private String className;
    private Integer status;
    /** R3：该教学班的授课教师 id（发布时校验「只能发到本人教学班」） */
    private Long teacherId;
    /** R3：班级人数（发布时校验「班级暂无学生不能发布」） */
    private Integer memberCount;
    private Long teachingId;
    private Long cohortId;
    private String cohortName;
}