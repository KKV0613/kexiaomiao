package com.kexiaomiao.score.client;

import com.kexiaomiao.common.web.Result;
import com.kexiaomiao.score.dto.QuestionVO;
import org.springframework.cloud.openfeign.FeignClient;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;

import java.util.List;
import java.util.Map;

/**
 * 调用题库服务（kxm-question）。
 *
 * 这是"服务拆分后不跨库读表"的落地：测验服务不再持有题库表，
 * 要题目内容只能走这个接口。
 */
@FeignClient(name = "kxm-question", path = "/inner/question")
public interface QuestionClient {

    @GetMapping("/{type}/{id}")
    Result<QuestionVO> get(@PathVariable("type") int type, @PathVariable("id") Long id);

    @PostMapping("/batch")
    Result<List<QuestionVO>> batch(@RequestBody BatchRequest req);

    @PostMapping("/load")
    Result<Map<Long, QuestionVO>> load(@RequestBody BatchRequest req);

    @GetMapping("/random")
    Result<List<Long>> randomIds(@org.springframework.web.bind.annotation.RequestParam("type") int type,
                                 @org.springframework.web.bind.annotation.RequestParam("count") int count);

    /** 请求体：与题库服务内部接口对齐（不要在两边各造一个字段名不同的 DTO） */
    class BatchRequest {
        private Integer type;
        private List<Long> ids;
        private boolean withAnswer = true;

        public BatchRequest() {
        }

        public BatchRequest(Integer type, List<Long> ids, boolean withAnswer) {
            this.type = type;
            this.ids = ids;
            this.withAnswer = withAnswer;
        }

        public Integer getType() {
            return type;
        }

        public void setType(Integer type) {
            this.type = type;
        }

        public List<Long> getIds() {
            return ids;
        }

        public void setIds(List<Long> ids) {
            this.ids = ids;
        }

        public boolean isWithAnswer() {
            return withAnswer;
        }

        public void setWithAnswer(boolean withAnswer) {
            this.withAnswer = withAnswer;
        }
    }
}