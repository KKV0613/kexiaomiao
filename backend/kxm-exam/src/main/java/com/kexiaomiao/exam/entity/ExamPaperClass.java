package com.kexiaomiao.exam.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.Data;
import lombok.EqualsAndHashCode;

/** 试卷按班发布（F8 / A2）：一份试卷可发到多个班级；无绑定行 = 全校可见的旧口径 */
@Data
@EqualsAndHashCode(callSuper = true)
@TableName("exam_paper_class")
public class ExamPaperClass extends BaseAudit {

    @TableId(type = IdType.AUTO)
    private Long id;

    private Long examinationId;
    private Long classId;
    /** R5：成绩是否已对该班发布 0/1 */
    private Integer scoreReleased;
    private java.time.LocalDateTime scoreReleaseTime;
    /** R3：班级名称快照（冗余展示） */
    private String className;
}