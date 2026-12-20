package com.kexiaomiao.score.service;

import com.kexiaomiao.common.exception.BizException;
import com.kexiaomiao.common.web.Result;
import com.kexiaomiao.score.client.QuestionClient;
import com.kexiaomiao.score.dto.QuestionVO;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;

import java.util.Collection;
import java.util.Collections;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

/**
 * 题库访问适配层：把 Feign 调用 + Result 拆包 + 异常兜底收敛到一处。
 *
 * <p>业务代码（组卷 / 判分）用起来和原来本地 QuestionService 一样，
 * 但底层已经是 HTTP 调用题库服务——拆分对业务代码透明。
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class QuestionGateway {

    private final QuestionClient questionClient;

    /** 单题；题目不存在或题库服务异常返回 null（判分时按"无标准答案"处理，不整单失败） */
    public QuestionVO get(int type, Long id) {
        if (id == null) {
            return null;
        }
        try {
            Result<QuestionVO> r = questionClient.get(type, id);
            return r == null ? null : r.getData();
        } catch (Exception e) {
            log.warn("调用题库服务取单题失败 type={} id={} : {}", type, id, e.getMessage());
            throw BizException.serviceUnavailable("题库服务暂不可用，请稍后重试");
        }
    }

    /** 按题型批量取题（默认带答案；学生作答传 withAnswer=false） */
    public List<QuestionVO> loadOfType(int type, List<Long> ids, boolean withAnswer) {
        if (ids == null || ids.isEmpty()) {
            return List.of();
        }
        try {
            Result<List<QuestionVO>> r = questionClient.batch(new QuestionClient.BatchRequest(type, ids, withAnswer));
            return r == null || r.getData() == null ? List.of() : r.getData();
        } catch (Exception e) {
            log.warn("调用题库服务批量取题失败 type={} 数量={} : {}", type, ids.size(), e.getMessage());
            throw BizException.serviceUnavailable("题库服务暂不可用，请稍后重试");
        }
    }

    /** 随机抽一批题目 id（组卷"随机组卷"用；随机逻辑放题库侧，避免拉全表过网络） */
    public List<Long> randomIds(int type, int count) {
        try {
            Result<List<Long>> r = questionClient.randomIds(type, count);
            return r == null || r.getData() == null ? List.of() : r.getData();
        } catch (Exception e) {
            log.warn("调用题库服务随机抽题失败 type={} : {}", type, e.getMessage());
            throw BizException.serviceUnavailable("题库服务暂不可用，请稍后重试");
        }
    }

    /** 批量取题，返回 id -> VO；供组卷装卷面使用 */
    public Map<Long, QuestionVO> loadByType(int type, List<Long> ids, boolean withAnswer) {
        Map<Long, QuestionVO> map = new HashMap<>();
        for (QuestionVO vo : loadOfType(type, ids, withAnswer)) {
            map.put(vo.getId(), vo);
        }
        return map;
    }

    /** 混合取题（只知道 id、题型靠索引表反查） */
    public Map<Long, QuestionVO> load(Collection<Long> ids) {
        if (ids == null || ids.isEmpty()) {
            return Collections.emptyMap();
        }
        try {
            Result<Map<Long, QuestionVO>> r = questionClient.load(
                    new QuestionClient.BatchRequest(null, ids.stream().toList(), true));
            return r == null || r.getData() == null ? Collections.emptyMap() : r.getData();
        } catch (Exception e) {
            log.warn("调用题库服务混合取题失败 : {}", e.getMessage());
            throw BizException.serviceUnavailable("题库服务暂不可用，请稍后重试");
        }
    }
}