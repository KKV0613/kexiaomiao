package com.kexiaomiao.course.dto;

import lombok.AllArgsConstructor;
import lombok.Data;
import lombok.NoArgsConstructor;

/** 排课时间段（R2）：周次 + 星期 + 节次 + 教室 */
@Data
@NoArgsConstructor
@AllArgsConstructor
public class TeachingSlot {
    /** 1=周一 … 7=周日 */
    private Integer weekday;
    /** 1-2 / 3-4 / 5-6 / 7-8 / 9-10 */
    private String sections;
    /** 1-16 / 1-8 / 1-16单 / 1-16双 */
    private String weeks;
    private String room;
}