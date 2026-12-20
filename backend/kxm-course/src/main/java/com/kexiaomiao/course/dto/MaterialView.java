package com.kexiaomiao.course.dto;

import com.kexiaomiao.course.entity.CourseMaterial;
import com.kexiaomiao.course.entity.KbTask;
import lombok.Data;

import java.time.LocalDateTime;

/**
 * 课件视图：元数据 + 最近一次建库任务的状态。
 * 前端列表/详情共用；不直接暴露实体，避免把 isDeleted / tenantCode 送出去。
 */
@Data
public class MaterialView {

    private Long id;
    private Long courseId;
    private Long chapterId;
    private String docId;
    private String fileName;
    private String objectKey;
    private String ext;
    private Long sizeBytes;
    private Integer version;
    private String status;
    private String uploaderName;
    private LocalDateTime createTime;

    private Long taskId;
    private Integer chunkCount;
    private Integer retryCount;
    private String errorMsg;
    private LocalDateTime finishedAt;

    public static MaterialView of(CourseMaterial m, KbTask task) {
        MaterialView v = new MaterialView();
        v.setId(m.getId());
        v.setCourseId(m.getCourseId());
        v.setChapterId(m.getChapterId());
        v.setDocId(m.getDocId());
        v.setFileName(m.getFileName());
        v.setObjectKey(m.getObjectKey());
        v.setExt(m.getExt());
        v.setSizeBytes(m.getSizeBytes());
        v.setVersion(m.getVersion());
        v.setStatus(m.getStatus());
        v.setUploaderName(m.getUploaderName());
        v.setCreateTime(m.getCreateTime());
        if (task != null) {
            v.setTaskId(task.getId());
            v.setChunkCount(task.getChunkCount());
            v.setRetryCount(task.getRetryCount());
            v.setErrorMsg(task.getErrorMsg());
            v.setFinishedAt(task.getFinishedAt());
        }
        return v;
    }
}
