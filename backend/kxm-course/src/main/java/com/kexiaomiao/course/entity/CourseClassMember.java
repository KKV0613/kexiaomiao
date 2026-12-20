package com.kexiaomiao.course.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.Data;

import java.time.LocalDateTime;

/** 班级成员（F8 / A2）。物理删除：退班/被移除后可凭邀请码重新入班（唯一键 class_id+user_id） */
@Data
@TableName("course_class_member")
public class CourseClassMember {

    @TableId(type = IdType.AUTO)
    private Long id;

    private Long classId;
    private Long courseId;
    private Long userId;
    private LocalDateTime joinedAt;
}