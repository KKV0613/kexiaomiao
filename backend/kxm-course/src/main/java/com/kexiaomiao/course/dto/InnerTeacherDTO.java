package com.kexiaomiao.course.dto;

import lombok.Data;

/** 内部：教师简要信息（来自 kxm-system /inner/cohort/teacher-list） */
@Data
public class InnerTeacherDTO {
    private Long userId;
    private String name;
    private String identifier;
    private String college;
}