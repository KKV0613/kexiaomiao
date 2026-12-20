package com.kexiaomiao.question.client;

import com.kexiaomiao.common.web.Result;
import org.springframework.cloud.openfeign.FeignClient;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestParam;

/**
 * 调用测验服务的内部接口，判断题目是否被试卷引用。
 * 题库服务不直连 exam 库，保持服务边界。
 */
@FeignClient(name = "kxm-exam", path = "/inner/exam")
public interface ExamRefClient {

    @GetMapping("/subject-referenced")
    Result<Boolean> subjectReferenced(@RequestParam("type") int type, @RequestParam("id") Long id);
}