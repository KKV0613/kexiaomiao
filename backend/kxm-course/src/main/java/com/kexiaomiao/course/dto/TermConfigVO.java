package com.kexiaomiao.course.dto;

import lombok.Data;

import java.time.LocalDate;
import java.time.LocalDateTime;

/** 学期起始日配置视图（R2.6） */
@Data
public class TermConfigVO {

    private Long id;
    private String term;
    /** 配置的第 1 周起始日（原样） */
    private LocalDate startDate;
    /** 系统实际按哪个周一算第 1 周 */
    private LocalDate week1Monday;
    private String remark;
    private LocalDateTime updateTime;
    /** 今天属于该学期的第几周（不在该学期范围内为 null） */
    private Integer currentWeek;
}