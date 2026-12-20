package com.kexiaomiao.course.dto;

import lombok.Data;

import java.time.LocalDateTime;

/** 班级视图（教师端管理 + 入班返回） */
@Data
public class ClassVO {
    private Long id;
    private Long courseId;
    private String className;
    private String inviteCode;
    private Integer status;
    private Integer memberCount;
    private Long teachingId;
    private Long cohortId;
    private String cohortName;
    private Long teacherId;
    private String teacherName;
    /** R5-3 到课册：应到人数（行政班学生数；未绑定行政班为 null） */
    private Integer cohortTotal;
    /** R5-3 到课册：还差多少学生没加入（未绑定行政班为 null） */
    private Integer notJoinedCount;
    /** R5-3：最近一位加入的学生姓名 / 加入时间（班级行「新加入」提示用） */
    private String lastJoinerName;
    private LocalDateTime lastJoinedAt;
    private LocalDateTime createTime;
}