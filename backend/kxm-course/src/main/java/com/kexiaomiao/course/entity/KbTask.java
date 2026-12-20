package com.kexiaomiao.course.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.Data;

import java.time.LocalDateTime;

/**
 * 知识库构建任务（F4）。一次上传或一次重建 = 一条任务。
 * 状态机：QUEUED → PARSING → INDEXING → SUCCESS / FAILED（FAILED 允许重建，retryCount 累加）。
 */
@Data
@TableName("kb_task")
public class KbTask {

    @TableId(type = IdType.AUTO)
    private Long id;

    private Long materialId;
    private String docId;
    private Long courseId;
    private String status;
    private Integer retryCount;
    private Integer chunkCount;
    private String errorMsg;

    private LocalDateTime createTime;
    private LocalDateTime startedAt;
    private LocalDateTime finishedAt;
    private LocalDateTime updateTime;
}
