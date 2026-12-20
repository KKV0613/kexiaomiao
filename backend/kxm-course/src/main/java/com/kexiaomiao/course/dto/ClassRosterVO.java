package com.kexiaomiao.course.dto;

import lombok.Data;

import java.util.List;

/** 班级名单（到课册）：已加入 + 未加入（按行政班名单对比） */
@Data
public class ClassRosterVO {
    private Long classId;
    private String className;
    private String cohortName;
    /** 是否绑定了行政班（未绑定则无法统计应到与未加入名单） */
    private boolean boundCohort;
    /** 应到人数（行政班学生数；未绑定为 null） */
    private Integer cohortTotal;
    private List<ClassMemberVO> joined;
    private List<ClassMemberVO> notJoined;
}