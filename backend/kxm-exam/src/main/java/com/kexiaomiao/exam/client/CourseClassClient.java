package com.kexiaomiao.exam.client;

import com.kexiaomiao.common.web.Result;
import com.kexiaomiao.exam.dto.ClassInnerDTO;
import org.springframework.cloud.openfeign.FeignClient;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestParam;

import java.util.List;

/**
 * 调用课程服务（kxm-course）的班级内部接口。
 * kxm-exam 不持有班级表：按班发布校验班级归属、取班级成员发通知、判学生可见性都走这里。
 */
@FeignClient(name = "kxm-course", path = "/inner/class", contextId = "examCourseClassClient")
public interface CourseClassClient {

    @GetMapping("/{id}")
    Result<ClassInnerDTO> get(@PathVariable("id") Long id);

    @PostMapping("/members")
    Result<List<Long>> members(@RequestBody List<Long> classIds);

    @GetMapping("/my-class-ids")
    Result<List<Long>> myClassIds(@RequestParam("userId") Long userId);
}