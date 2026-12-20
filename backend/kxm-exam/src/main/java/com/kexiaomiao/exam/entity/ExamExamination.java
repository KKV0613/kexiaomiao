package com.kexiaomiao.exam.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableField;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.Data;
import lombok.EqualsAndHashCode;

/** 试卷（底座叫 examination） */
@Data
@EqualsAndHashCode(callSuper = true)
@TableName("exam_examination")
public class ExamExamination extends BaseAudit {

    @TableId(type = IdType.AUTO)
    private Long id;

    private String examinationName;
    /** 0 考试 / 1 练习 */
    private Integer type;
    private String attention;
    private java.time.LocalDateTime startTime;
    private java.time.LocalDateTime endTime;
    private Integer totalScore;
    /** 0 草稿 / 1 已发布 / 2 已结束 */
    private Integer status;
    private Long courseId;
    private String remark;
    private String tags;
    private Integer answerType;
    private Integer accessType;
    private Integer maxExamCnt;
    private Integer showSubjectType;
    private Integer examDurationMinute;
    /** R3：阅卷方式 0 主观题人工阅 / 1 AI 辅助评分 */
    private Integer gradeMode;
    /** R3：组卷来源 0 手动 / 1 文件导入 */
    private Integer source;
    private String sourceFile;
    private Integer sort;

    /** 学生端列表：我在这张卷上的状态 0 未开始 / 1 作答中 / 2 已完成（非表字段，仅 page 接口回填） */
    @TableField(exist = false)
    private Integer myState;
    /** 学生端列表：进行中的答卷 id（用于「继续答题」） */
    @TableField(exist = false)
    private Long myRecordId;
    /** 学生端列表：我的成绩是否已发布（已完成且老师已发布才可看成绩） */
    @TableField(exist = false)
    private Boolean myScoreReleased;
}