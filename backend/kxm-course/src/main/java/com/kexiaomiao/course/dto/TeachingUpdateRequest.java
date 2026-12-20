package com.kexiaomiao.course.dto;

import jakarta.validation.constraints.Size;
import lombok.Data;

import java.util.List;

/** 编辑排课（R1+R2）：学期 / 时间段；课程/教师/行政班不可改（要换就删了重排） */
@Data
public class TeachingUpdateRequest {

    @Size(max = 32, message = "学期不能超过 32 个字")
    private String term;

    @Size(max = 128, message = "上课时间地点不能超过 128 个字")
    private String scheduleDesc;

    /** R2：结构化多时间段；传了就覆盖原时间段 */
    private List<TeachingSlot> slots;
}