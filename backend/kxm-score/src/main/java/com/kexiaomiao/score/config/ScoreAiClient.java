package com.kexiaomiao.score.config;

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
 * R5-2：调 Python AI 服务的 /v1/score（主观题 rubric 评分）。
 * base-url 每次从 Environment 取：Nacos / 环境变量改了 kxm.ai.base-url 立即生效。
 */
@Slf4j
@Component
public class ScoreAiClient {

    private final Environment env;
    private final ObjectMapper om;
    private final RestClient rest;

    public ScoreAiClient(Environment env, ObjectMapper om) {
        this.env = env;
        this.om = om;
        SimpleClientHttpRequestFactory f = new SimpleClientHttpRequestFactory();
        f.setConnectTimeout(3000);
        f.setReadTimeout(90_000); // 云端大模型单题评分通常 3~15s，给足余量；超时由任务状态机兜底
        this.rest = RestClient.builder().requestFactory(f).build();
    }

    public String baseUrl() {
        return env.getProperty("kxm.ai.base-url", "http://127.0.0.1:8000");
    }

    /** 调 /v1/score，返回原始 JSON（调用方判 code）；网络/超时异常抛 AiCallException */
    public JsonNode score(String question, String referenceAnswer, String studentAnswer, int totalScore) {
        Map<String, Object> body = new HashMap<>();
        body.put("question", question);
        body.put("reference_answer", referenceAnswer);
        body.put("student_answer", studentAnswer);
        body.put("total_score", totalScore);
        try {
            String resp = rest.post()
                    .uri(baseUrl() + "/v1/score")
                    .contentType(MediaType.APPLICATION_JSON)
                    .body(body)
                    .retrieve()
                    .body(String.class);
            return om.readTree(resp);
        } catch (ResourceAccessException e) {
            throw new AiCallException("AI 服务不可达（" + baseUrl() + "）：" + e.getMessage());
        } catch (Exception e) {
            throw new AiCallException("调用 AI 评分接口失败：" + e.getMessage());
        }
    }

    /** A4 学情诊断：调 /v1/diagnosis，把后端算好的成绩事实交给模型解释（内部服务，不对学生直出） */
    public JsonNode diagnose(Map<String, Object> body) {
        try {
            String resp = rest.post()
                    .uri(baseUrl() + "/v1/diagnosis")
                    .contentType(MediaType.APPLICATION_JSON)
                    .body(body)
                    .retrieve()
                    .body(String.class);
            return om.readTree(resp);
        } catch (ResourceAccessException e) {
            throw new AiCallException("AI 服务不可达（" + baseUrl() + "）：" + e.getMessage());
        } catch (Exception e) {
            throw new AiCallException("调用 AI 学情诊断接口失败：" + e.getMessage());
        }
    }

    public static class AiCallException extends RuntimeException {
        public AiCallException(String msg) {
            super(msg);
        }
    }
}