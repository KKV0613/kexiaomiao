package com.kexiaomiao.course.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import lombok.Data;

import java.util.List;

/** 管理员排课请求（R1+R2）：课程 × 教师 × 行政班 × 学期 + 结构化时间段 */
@Data
public class TeachingSaveRequest {

    @NotNull(message = "课程不能为空")
    private Long courseId;

    @NotNull(message = "授课教师不能为空")
    private Long teacherId;

    @NotNull(message = "行政班不能为空")
    private Long cohortId;

    @NotBlank(message = "学期不能为空")
    @Size(max = 32, message = "学期不能超过 32 个字")
    private String term;

    @Size(max = 128, message = "上课时间地点不能超过 128 个字")
    private String scheduleDesc;

    /** R2：结构化多时间段（周次/星期/节次/教室），非空时自动生成 scheduleDesc */
    private List<TeachingSlot> slots;
}