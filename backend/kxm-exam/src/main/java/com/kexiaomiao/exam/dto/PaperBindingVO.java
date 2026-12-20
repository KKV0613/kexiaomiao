package com.kexiaomiao.exam.dto;

import lombok.Data;

import java.time.LocalDateTime;

/** R3 试卷的班级绑定视图（教师发布弹窗里展示：已发到哪些班、成绩是否已发布） */
@Data
public class PaperBindingVO {

    private Long id;
    private Long examinationId;
    private Long classId;
    private String className;
    private Integer scoreReleased;
    private LocalDateTime scoreReleaseTime;
    private LocalDateTime createTime;
}