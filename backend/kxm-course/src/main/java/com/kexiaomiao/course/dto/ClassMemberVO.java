package com.kexiaomiao.course.dto;

import lombok.Data;

import java.time.LocalDateTime;

/** 班级成员视图（教师端） */
@Data
public class ClassMemberVO {
    private Long userId;
    private String name;
    private String identifier;
    private LocalDateTime joinedAt;
}