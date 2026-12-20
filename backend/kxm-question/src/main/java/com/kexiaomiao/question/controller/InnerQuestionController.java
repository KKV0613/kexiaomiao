package com.kexiaomiao.question.controller;

import com.kexiaomiao.common.web.Result;
import com.kexiaomiao.question.dto.QuestionVO;
import com.kexiaomiao.question.service.QuestionService;
import lombok.Data;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.Map;

/**
 * 服务间内部接口（供 kxm-exam / kxm-score 通过 OpenFeign 调用）。
 *
 * <p>注意：/inner/** 不在网关路由里，只能被集群内部访问，不对外暴露。
 * 这是"服务拆分后不跨库读表"的关键——测验服务要题目内容，只能走这里，不能直连 kxm_exam 库的题目表。
 */
@RestController
@RequestMapping("/inner/question")
@RequiredArgsConstructor
public class InnerQuestionController {

    private final QuestionService questionService;

    /** 单题（按题型 + id，自增主键下必须成对定位） */
    @GetMapping("/{type}/{id}")
    public Result<QuestionVO> get(@PathVariable int type, @PathVariable Long id) {
        return Result.ok(questionService.get(type, id));
    }

    /** 按题型批量取题（组卷装卷面、判分取标准答案都走这里） */
    @PostMapping("/batch")
    public Result<List<QuestionVO>> batch(@RequestBody BatchRequest req) {
        if (req == null || req.getIds() == null || req.getIds().isEmpty()) {
            return Result.ok(List.of());
        }
        List<QuestionVO> list = questionService.loadOfType(
                req.getType() == null ? QuestionService.TYPE_CHOICE : req.getType(), req.getIds());
        if (!req.isWithAnswer()) {
            list.forEach(vo -> {
                vo.setAnswer(null);
                vo.setAnalysis(null);
            });
        }
        return Result.ok(list);
    }

    /** 按 id 混合取题（索引表反查题型，用于"只知道 id 不知道题型"的场景） */
    @PostMapping("/load")
    public Result<Map<Long, QuestionVO>> load(@RequestBody BatchRequest req) {
        boolean withAnswer = req != null && req.isWithAnswer();
        return Result.ok(questionService.load(req == null ? null : req.getIds(), withAnswer));
    }

    /** 随机抽一批题目 id（组卷"随机组卷"用；随机逻辑留在题库侧，不把全表拉过网络） */
    @GetMapping("/random")
    public Result<List<Long>> random(@RequestParam(defaultValue = "0") int type,
                                     @RequestParam(defaultValue = "5") int count) {
        return Result.ok(questionService.randomIds(type, count));
    }

    /** 题库概览（首页统计） */
    @GetMapping("/stats")
    public Result<Map<String, Object>> stats() {
        return Result.ok(questionService.stats());
    }

    @Data
    public static class BatchRequest {
        /** 0 单选 / 1 简答 / 2 判断 / 3 多选 / 4 填空 */
        private Integer type;
        private List<Long> ids;
        /** 是否带标准答案与解析；学生作答必须传 false */
        private boolean withAnswer = true;
    }
}