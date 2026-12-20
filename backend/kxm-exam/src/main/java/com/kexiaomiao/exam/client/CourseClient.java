package com.kexiaomiao.exam.client;

import com.kexiaomiao.common.web.Result;
import org.springframework.cloud.openfeign.FeignClient;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestParam;

import java.util.List;

/**
 * 调用课程服务（kxm-course）的课程归属内部接口（R3）。
 * 试卷必须属于「自己的课程」：课程归属由课程服务判定（管理员 / 课程 owner / 有该课授课任务的教师）。
 */
@FeignClient(name = "kxm-course", path = "/inner/course", contextId = "examCourseClient")
public interface CourseClient {

    @GetMapping("/{id}/can-manage")
    Result<Boolean> canManage(@PathVariable("id") Long courseId,
                              @RequestParam("userId") Long userId,
                              @RequestParam("admin") boolean admin);

    @GetMapping("/my-ids")
    Result<List<Long>> myCourseIds(@RequestParam("userId") Long userId);
}