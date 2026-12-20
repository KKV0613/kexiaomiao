package com.kexiaomiao.course.client;

import com.kexiaomiao.common.web.Result;
import com.kexiaomiao.course.dto.InnerCohortDTO;
import com.kexiaomiao.course.dto.InnerTeacherDTO;
import com.kexiaomiao.course.dto.InnerUserInfoDTO;
import org.springframework.cloud.openfeign.FeignClient;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestParam;

import java.util.List;

/** 调用 system 服务（kxm-system）的教务内部接口：校验行政班/教师、查学生所属行政班 */
@FeignClient(name = "kxm-system", path = "/inner/cohort")
public interface SystemCohortClient {

    @GetMapping("/{id}")
    Result<InnerCohortDTO> get(@PathVariable("id") Long id);

    @GetMapping("/user-info")
    Result<InnerUserInfoDTO> userInfo(@RequestParam("userId") Long userId);

    @GetMapping("/{id}/student-ids")
    Result<List<Long>> studentIds(@PathVariable("id") Long id);

    /** R2：全部行政班（排课 Excel 导入按班名匹配） */
    @GetMapping("/list")
    Result<List<InnerCohortDTO>> cohortList();

    /** R2：全部教师（排课 Excel 导入按姓名/工号匹配） */
    @GetMapping("/teacher-list")
    Result<List<InnerTeacherDTO>> teacherList();
}