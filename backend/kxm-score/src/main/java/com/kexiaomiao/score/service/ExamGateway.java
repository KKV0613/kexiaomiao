package com.kexiaomiao.score.service;

import com.kexiaomiao.common.exception.BizException;
import com.kexiaomiao.common.web.Result;
import com.kexiaomiao.score.client.ExamClient;
import com.kexiaomiao.score.dto.ExamInnerDTO;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;

import java.util.Collections;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

/**
 * 试卷元数据访问层：收敛 Feign 调用 + Result 拆包 + 异常兜底。
 *
 * <p>兜底策略：取不到试卷时返回 null，由业务层抛"试卷不存在"，
 * 而不是把 Feign 的 500 直接透给前端——否则前端只会看到"服务器内部错误"，无法定位。
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class ExamGateway {

    private final ExamClient examClient;

    public ExamInnerDTO get(Long examId) {
        if (examId == null) {
            return null;
        }
        try {
            Result<ExamInnerDTO> r = examClient.get(examId);
            return r == null ? null : r.getData();
        } catch (Exception e) {
            log.warn("调用测验服务取试卷失败 examId={} : {}", examId, e.getMessage());
            // 服务不可用要报"暂不可用"而不是返回 null 让业务层误报"试卷不存在"
            throw BizException.serviceUnavailable("考试服务暂不可用，请稍后重试");
        }
    }

    /** A2 按班发布：学生是否被允许作答该试卷（按班绑定的卷只允许本班学生开考） */
    public boolean allowed(Long examId, Long userId) {
        try {
            Result<Boolean> r = examClient.allowed(examId, userId);
            return r != null && Boolean.TRUE.equals(r.getData());
        } catch (Exception e) {
            log.warn("调用测验服务校验试卷可见性失败 examId={} userId={} : {}", examId, userId, e.getMessage());
            throw BizException.serviceUnavailable("考试服务暂不可用，请稍后重试");
        }
    }

    /**
     * R5 成绩发布状态：该生所在班级是否已发布本卷成绩。
     * 查不到/服务异常时按「未发布」处理（fail-closed，宁可暂不展示也不提前泄分）。
     */
    public boolean scoreReleased(Long examId, Long userId) {
        if (examId == null || userId == null) {
            return false;
        }
        try {
            Result<Boolean> r = examClient.scoreReleased(examId, userId);
            return r != null && Boolean.TRUE.equals(r.getData());
        } catch (Exception e) {
            log.warn("调用测验服务查成绩发布状态失败 examId={} userId={} : {}", examId, userId, e.getMessage());
            return false;
        }
    }

    /** R5-3 成绩发布台：取教师（或管理员全部）可发布的试卷×班级绑定；失败直接抛服务不可用，避免误判为空 */
    public List<com.kexiaomiao.score.dto.ScoreConsoleBindingDTO> scoreConsole(Long teacherId, boolean admin) {
        try {
            Result<List<com.kexiaomiao.score.dto.ScoreConsoleBindingDTO>> r = examClient.scoreConsole(teacherId, admin);
            return r == null || r.getData() == null ? Collections.emptyList() : r.getData();
        } catch (Exception e) {
            log.warn("调用测验服务取成绩发布台失败 teacherId={} : {}", teacherId, e.getMessage());
            throw BizException.serviceUnavailable("考试服务暂不可用，请稍后重试");
        }
    }

    /** 学生端：该生所在班级已发布成绩的试卷绑定；失败按空处理（学生端成绩接口不因它整体失败） */
    public List<com.kexiaomiao.score.dto.ScoreConsoleBindingDTO> studentReleased(Long userId) {
        if (userId == null) {
            return Collections.emptyList();
        }
        try {
            Result<List<com.kexiaomiao.score.dto.ScoreConsoleBindingDTO>> r = examClient.studentReleased(userId);
            return r == null || r.getData() == null ? Collections.emptyList() : r.getData();
        } catch (Exception e) {
            log.warn("调用测验服务取学生已发布绑定失败 userId={} : {}", userId, e.getMessage());
            return Collections.emptyList();
        }
    }

    /** 批量取试卷（成绩列表显示试卷名，一次调用解决，避免 N+1） */
    public Map<Long, ExamInnerDTO> batch(List<Long> examIds) {
        if (examIds == null || examIds.isEmpty()) {
            return Collections.emptyMap();
        }
        Map<Long, ExamInnerDTO> map = new HashMap<>();
        try {
            Result<List<ExamInnerDTO>> r = examClient.batch(examIds.stream().distinct().toList());
            if (r != null && r.getData() != null) {
                for (ExamInnerDTO dto : r.getData()) {
                    map.put(dto.getId(), dto);
                }
            }
        } catch (Exception e) {
            log.warn("调用测验服务批量取试卷失败 数量={} : {}", examIds.size(), e.getMessage());
        }
        return map;
    }
}