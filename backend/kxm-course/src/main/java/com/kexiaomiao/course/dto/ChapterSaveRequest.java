package com.kexiaomiao.course.dto;

import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import lombok.Data;

/** A1：章节新增 / 编辑请求（F8 课程建设） */
@Data
public class ChapterSaveRequest {

    @NotBlank(message = "章节标题不能为空")
    @Size(max = 128, message = "章节标题不能超过 128 个字符")
    private String title;

    /** 学习目标 / 章节说明 */
    @Size(max = 255, message = "章节说明不能超过 255 个字符")
    private String chapterDesc;

    /** 难度标签 1 基础 / 2 进阶 / 3 挑战；不传默认 2 */
    @Min(value = 1, message = "章节难度只能为 1~3")
    @Max(value = 3, message = "章节难度只能为 1~3")
    private Integer level;
}