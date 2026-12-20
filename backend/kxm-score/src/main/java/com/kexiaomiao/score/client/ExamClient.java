package com.kexiaomiao.score.client;

import com.kexiaomiao.common.web.Result;
import com.kexiaomiao.score.dto.ExamInnerDTO;
import org.springframework.cloud.openfeign.FeignClient;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestParam;

import java.util.List;

/**
 * 调用测验服务（kxm-exam）取试卷元数据。
 *
 * 成绩服务不持有 exam_examination / exam_examination_subject 表，判分和成绩展示所需的
 * 试卷名、总分、卷面题目引用全部走这个接口。
 */
@FeignClient(name = "kxm-exam", path = "/inner/exam")
public interface ExamClient {

    @GetMapping("/{id}")
    Result<ExamInnerDTO> get(@PathVariable("id") Long id);

    /** A2 按班发布：学生能否作答该试卷（已发布 且 未绑定班级或在本班绑定里） */
    @GetMapping("/{id}/allowed")
    Result<Boolean> allowed(@PathVariable("id") Long id, @RequestParam("userId") Long userId);

    @PostMapping("/batch")
    Result<List<ExamInnerDTO>> batch(@RequestBody List<Long> ids);
}