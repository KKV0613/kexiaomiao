package com.kexiaomiao.exam.dto;

import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.Size;
import lombok.Data;

import java.time.LocalDateTime;
import java.util.List;

/** 新建试卷请求：显式选题或按题型随机抽题 */
@Data
public class PaperSaveRequest {

    @Size(max = 255, message = "试卷名称不能超过 255 个字符")
    private String examinationName;
    /** 0 考试 / 1 练习 */
    @Min(value = 0, message = "试卷类型只能为 0（考试）或 1（练习）")
    @Max(value = 1, message = "试卷类型只能为 0（考试）或 1（练习）")
    private Integer type;
    @Size(max = 3000, message = "注意事项不能超过 3000 个字符")
    private String attention;
    @Size(max = 255, message = "备注不能超过 255 个字符")
    private String remark;
    @Size(max = 255, message = "标签不能超过 255 个字符")
    private String tags;
    private Long courseId;
    private LocalDateTime startTime;
    private LocalDateTime endTime;
    /** 考试时长（分钟）0~1440，0 = 不限时，默认 60（R3：时长可选） */
    @Min(value = 0, message = "考试时长必须在 0~1440 分钟之间（0 表示不限时）")
    @Max(value = 1440, message = "考试时长必须在 0~1440 分钟之间（0 表示不限时）")
    private Integer durationMinute;
    /** R3：阅卷方式 0 主观题人工阅（默认）/ 1 主观题 AI 辅助评分 */
    @Min(value = 0, message = "阅卷方式只能为 0 或 1")
    @Max(value = 1, message = "阅卷方式只能为 0 或 1")
    private Integer gradeMode;
    /** 允许作答次数：0 = 不限次，默认 1（不传就是只能考一次） */
    @Min(value = 0, message = "允许作答次数不能为负数")
    private Integer maxExamCnt;
    /** 0 草稿 / 1 直接发布 */
    @Min(value = 0, message = "试卷状态只能为 0（草稿）或 1（发布）")
    @Max(value = 1, message = "试卷状态只能为 0（草稿）或 1（发布）")
    private Integer status;
    /** 显式选题（题型 + id） */
    private List<SubjectRef> subjects;
    /** 兼容写法：只给 id 时按单选题处理 */
    private List<Long> subjectIds;
    /** 随机抽题数量（从单选题池随机取），与 subjectIds 二选一 */
    private Integer randomCount;
}