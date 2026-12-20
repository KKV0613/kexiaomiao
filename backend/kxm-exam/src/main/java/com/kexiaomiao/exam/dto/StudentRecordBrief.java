package com.kexiaomiao.exam.dto;

import lombok.Data;

/** 学生端试卷列表里「我的作答记录」轻量摘要（用于标注已完成 / 作答中） */
@Data
public class StudentRecordBrief {
    private Long recordId;
    private Long examId;
    /** 0 未交卷 / 1 已交卷 */
    private Integer submitStatus;
}