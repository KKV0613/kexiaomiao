package com.kexiaomiao.course.dto;

import lombok.Data;

import java.util.List;

/** 学生课表一行（R1+R2）：来自本行政班的排课，带「是否已加入该课教学班」 */
@Data
public class TimetableVO {
    private Long id;
    private Long courseId;
    private String courseName;
    private Long teacherId;
    private String teacherName;
    private String term;
    private String scheduleDesc;
    /** R2：结构化时间段 */
    private List<TeachingSlot> slots;
    /** 0 教师未开教学班（还不能加入） / 1 已开教学班 */
    private Integer status;
    private Long classId;
    private String className;
    /** 当前学生是否已在该课教学班中 */
    private Boolean joined;
}