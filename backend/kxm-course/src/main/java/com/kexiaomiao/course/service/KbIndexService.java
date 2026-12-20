package com.kexiaomiao.course.service;

import com.baomidou.mybatisplus.core.toolkit.Wrappers;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.kexiaomiao.course.config.AiKbClient;
import com.kexiaomiao.course.config.KbMqProducer;
import com.kexiaomiao.course.config.MinioStorage;
import com.kexiaomiao.course.entity.CourseMaterial;
import com.kexiaomiao.course.entity.KbChunk;
import com.kexiaomiao.course.entity.KbTask;
import com.kexiaomiao.course.mapper.CourseMaterialMapper;
import com.kexiaomiao.course.mapper.KbChunkMapper;
import com.kexiaomiao.course.mapper.KbTaskMapper;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;

import java.time.LocalDateTime;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;

/**
 * 课件向量化消费者业务（F4）。
 *
 * 状态机：QUEUED → PARSING → INDEXING → SUCCESS / FAILED。
 * 幂等：① 任务状态 CAS（只有 QUEUED 能转 PARSING，重复消息直接丢）；
 *      ② 写切片前先按 doc_id 删旧行，Qdrant 侧 add_chunks 也先删旧点 → 重建不膨胀；
 * 单飞：同一份课件同一时刻只允许一个任务在跑，并发重建的另一条直接判失败并说明原因。
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class KbIndexService {

    private final CourseMaterialMapper materialMapper;
    private final KbTaskMapper taskMapper;
    private final KbChunkMapper chunkMapper;
    private final MinioStorage storage;
    private final AiKbClient ai;
    private final KbMqProducer mqProducer;
    private final ObjectMapper objectMapper;

    /** RocketMQ topic 名只允许 [%|a-zA-Z0-9_-]，不能带点（kb.index 会被 broker 以非法字符拒绝） */
    @Value("${kxm.rocketmq.kb-topic:kb_index}")
    private String kbTopic;

    /** materialId -> 是否正在索引（单飞锁） */
    private final ConcurrentHashMap<Long, Boolean> running = new ConcurrentHashMap<>();

    public void handle(Long taskId) {
        KbTask task = taskMapper.selectById(taskId);
        if (task == null) {
            log.warn("任务不存在，忽略消息 taskId={}", taskId);
            return;
        }
        // 幂等闸门：只有 QUEUED 才能推进；重复投递在这里就被挡掉
        int moved = taskMapper.update(null, Wrappers.<KbTask>lambdaUpdate()
                .eq(KbTask::getId, taskId)
                .eq(KbTask::getStatus, "QUEUED")
                .set(KbTask::getStatus, "PARSING")
                .set(KbTask::getStartedAt, LocalDateTime.now()));
        if (moved == 0) {
            log.info("任务非 QUEUED，跳过 taskId={} status={}", taskId, task.getStatus());
            return;
        }
        task.setStatus("PARSING");

        Long materialId = task.getMaterialId();
        if (running.putIfAbsent(materialId, Boolean.TRUE) != null) {
            fail(task, materialId, "同一课件已有重建任务在执行，请稍后刷新状态");
            return;
        }
        try {
            doIndex(task);
        } catch (AiKbClient.AiCallException e) {
            fail(task, materialId, e.getMessage());
        } catch (Exception e) {
            log.error("课件索引异常 taskId={}", taskId, e);
            fail(task, materialId, "索引失败：" + e.getMessage());
        } finally {
            running.remove(materialId);
        }
    }

    private void doIndex(KbTask task) {
        CourseMaterial material = materialMapper.selectById(task.getMaterialId());
        if (material == null) {
            failWithoutMaterial(task, "课件已删除，任务终止");
            return;
        }
        if (!task.getDocId().equals(material.getDocId())) {
            fail(task, material.getId(), "课件已被替换，旧版本任务作废");
            return;
        }
        updateStatus(task, material, "INDEXING");

        String url = storage.presignGet(material.getObjectKey(), 15);
        JsonNode resp = ai.ingest(material.getDocId(), material.getCourseId(), material.getFileName(),
                url, material.getExt());
        int code = resp.path("code").asInt(500);
        if (code != 200) {
            fail(task, material.getId(), resp.path("msg").asText("AI 返回失败"));
            return;
        }
        JsonNode data = resp.path("data");
        JsonNode chunks = data.path("chunks");
        int count = data.path("chunk_count").asInt(chunks.size());

        // 重建前清旧切片：同一 doc_id 重复索引不膨胀
        chunkMapper.delete(Wrappers.<KbChunk>lambdaQuery().eq(KbChunk::getDocId, material.getDocId()));
        for (JsonNode c : chunks) {
            KbChunk row = new KbChunk();
            row.setDocId(material.getDocId());
            row.setMaterialId(material.getId());
            row.setCourseId(material.getCourseId());
            row.setChunkIndex(c.path("index").asInt());
            row.setContent(c.path("text").asText(""));
            row.setTokenCount(c.path("chars").asInt(row.getContent().length()));
            row.setQdrantPointId(c.path("point_id").asText(null));
            row.setCreateTime(LocalDateTime.now());
            chunkMapper.insert(row);
        }

        task.setStatus("SUCCESS");
        task.setChunkCount(count);
        task.setErrorMsg(null);
        task.setFinishedAt(LocalDateTime.now());
        taskMapper.updateById(task);

        material.setStatus("SUCCESS");
        materialMapper.updateById(material);
        log.info("课件索引完成 docId={} chunks={} pages={}", material.getDocId(), count,
                data.path("pages").asInt());
    }

    private void updateStatus(KbTask task, CourseMaterial material, String status) {
        task.setStatus(status);
        taskMapper.updateById(task);
        material.setStatus(status);
        materialMapper.updateById(material);
    }

    private void fail(KbTask task, Long materialId, String msg) {
        String trimmed = msg == null ? "未知错误" : (msg.length() > 480 ? msg.substring(0, 480) : msg);
        task.setStatus("FAILED");
        task.setErrorMsg(trimmed);
        task.setFinishedAt(LocalDateTime.now());
        taskMapper.updateById(task);
        CourseMaterial m = materialMapper.selectById(materialId);
        if (m != null) {
            m.setStatus("FAILED");
            materialMapper.updateById(m);
        }
        log.warn("课件索引失败 taskId={} docId={}：{}", task.getId(), task.getDocId(), trimmed);
    }

    private void failWithoutMaterial(KbTask task, String msg) {
        task.setStatus("FAILED");
        task.setErrorMsg(msg);
        task.setFinishedAt(LocalDateTime.now());
        taskMapper.updateById(task);
    }

    /** 新建任务并投递消息；投递失败把任务标 FAILED（课件已存，可重建） */
    public Long submit(CourseMaterial material, int retryCount) {
        KbTask task = new KbTask();
        task.setMaterialId(material.getId());
        task.setDocId(material.getDocId());
        task.setCourseId(material.getCourseId());
        task.setStatus("QUEUED");
        task.setRetryCount(retryCount);
        task.setChunkCount(0);
        task.setCreateTime(LocalDateTime.now());
        taskMapper.insert(task);

        try {
            // 消息体只带 taskId：消费者回库取权威数据，避免消息体过大与字段漂移
            String payload = objectMapper.writeValueAsString(Map.of("taskId", task.getId()));
            mqProducer.send(kbTopic, payload);
        } catch (Exception e) {
            task.setStatus("FAILED");
            task.setErrorMsg(e.getMessage() == null ? "消息投递失败" : e.getMessage());
            task.setFinishedAt(LocalDateTime.now());
            taskMapper.updateById(task);
            material.setStatus("FAILED");
            materialMapper.updateById(material);
        }
        return task.getId();
    }
}
