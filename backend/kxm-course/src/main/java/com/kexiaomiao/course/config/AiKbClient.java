package com.kexiaomiao.course.config;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import lombok.extern.slf4j.Slf4j;
import org.springframework.core.env.Environment;
import org.springframework.http.MediaType;
import org.springframework.http.client.SimpleClientHttpRequestFactory;
import org.springframework.stereotype.Component;
import org.springframework.web.client.ResourceAccessException;
import org.springframework.web.client.RestClient;

import java.util.HashMap;
import java.util.Map;

/**
 * 调 Python AI 服务的客户端（F4）。
 * base-url 每次从 Environment 取：Nacos 改了 kxm.ai.base-url 立即生效，
 * B8「AI 不可达 → 任务失败 → 恢复后重试成功」就是靠这个开关注入的。
 */
@Slf4j
@Component
public class AiKbClient {

    private final Environment env;
    private final ObjectMapper om;
    private final RestClient rest;

    public AiKbClient(Environment env, ObjectMapper om) {
        this.env = env;
        this.om = om;
        SimpleClientHttpRequestFactory f = new SimpleClientHttpRequestFactory();
        f.setConnectTimeout(3000);
        f.setReadTimeout(600_000);   // 解析 + 本机 2560 维 embedding（分批），大课件要给足
        this.rest = RestClient.builder().requestFactory(f).build();
    }

    public String baseUrl() {
        return env.getProperty("kxm.ai.base-url", "http://127.0.0.1:8000");
    }

    public JsonNode ingest(String docId, Long courseId, String title, String url, String ext) {
        Map<String, Object> body = new HashMap<>();
        body.put("doc_id", docId);
        body.put("course_id", courseId);
        body.put("title", title);
        body.put("url", url);
        body.put("ext", ext);
        try {
            String resp = rest.post()
                    .uri(baseUrl() + "/v1/kb/ingest")
                    .contentType(MediaType.APPLICATION_JSON)
                    .body(body)
                    .retrieve()
                    .body(String.class);
            return om.readTree(resp);
        } catch (ResourceAccessException e) {
            throw new AiCallException("AI 服务不可达（" + baseUrl() + "）：" + e.getMessage());
        } catch (Exception e) {
            throw new AiCallException("调用 AI 入库接口失败：" + e.getMessage());
        }
    }

    public void deleteDocument(String docId) {
        try {
            rest.delete().uri(baseUrl() + "/v1/index/" + docId).retrieve().toBodilessEntity();
        } catch (Exception e) {
            // 向量删除失败不能让"删课件"整体失败：库里已软删，向量由重建/清理兜底
            log.warn("删除向量失败 docId={}：{}", docId, e.getMessage());
        }
    }

    public static class AiCallException extends RuntimeException {
        public AiCallException(String msg) {
            super(msg);
        }
    }
}
