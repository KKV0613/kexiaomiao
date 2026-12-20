package com.kexiaomiao.api.dto;

import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import lombok.Data;

@Data
public class CourseSaveRequest {

    private Long id;

    @NotBlank(message = "课程名称不能为空")
    @Size(max = 128, message = "课程名称不能超过 128 个字符")
    private String courseName;

    @Size(max = 128, message = "学院不能超过 128 个字符")
    private String college;
    @Size(max = 128, message = "专业不能超过 128 个字符")
    private String major;
    @Size(max = 128, message = "教师不能超过 128 个字符")
    private String teacher;
    @Size(max = 20000, message = "课程描述不能超过 20000 个字符")
    private String courseDescription;
    @Size(max = 255, message = "类别不能超过 255 个字符")
    private String cateName;
    @Size(max = 255, message = "标签不能超过 255 个字符")
    private String tags;
    /** 课程大纲 / 一句话要点 */
    @Size(max = 255, message = "大纲要点不能超过 255 个字符")
    private String simpleDesc;
    /** 难度等级 1~5，默认 3 */
    @Min(value = 1, message = "难度等级必须在 1~5 之间")
    @Max(value = 5, message = "难度等级必须在 1~5 之间")
    private Integer level;
    /** 0 上架 / 1 下架 */
    @Min(value = 0, message = "课程状态只能为 0 或 1")
    @Max(value = 1, message = "课程状态只能为 0 或 1")
    private Integer courseStatus;
}