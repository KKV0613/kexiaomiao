package com.kexiaomiao.score.service;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.kexiaomiao.score.dto.ExamInnerDTO;
import com.kexiaomiao.score.entity.ExamExaminationRecord;
import com.kexiaomiao.score.mapper.ExamExaminationRecordMapper;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

import java.time.LocalDateTime;
import java.util.List;
import java.util.Map;
import java.util.Objects;

/**
 * R3 自动收卷定时任务：每 15 秒扫一遍「未交卷」的答卷，
 * 若已超过有效截止时间（开考+考试时长 或 试卷截止时间）→ 自动收卷（已保存的答案照收并判分）。
 */
@Slf4j
@Component
@RequiredArgsConstructor
public class AutoSubmitJob {

    private final ExamExaminationRecordMapper recordMapper;
    private final ExamGateway examGateway;
    private final AutoSubmitService autoSubmitService;

    @Scheduled(fixedDelayString = "${kxm.score.auto-submit-ms:15000}",
            initialDelayString = "${kxm.score.auto-submit-initial-ms:20000}")
    public void scheduledScan() {
        try {
            int n = scan();
            if (n > 0) {
                log.info("自动收卷扫描：本次收卷 {} 份超时未交的答卷", n);
            }
        } catch (Exception e) {
            log.warn("自动收卷扫描失败：{}", e.getMessage());
        }
    }

    /** 扫描并自动收卷，返回本次收卷份数（管理员手动触发 / 用例调用） */
    public int scan() {
        List<ExamExaminationRecord> pending = recordMapper.selectList(new LambdaQueryWrapper<ExamExaminationRecord>()
                .eq(ExamExaminationRecord::getSubmitStatus, 0));
        if (pending == null || pending.isEmpty()) {
            return 0;
        }
        List<Long> examIds = pending.stream()
                .map(ExamExaminationRecord::getExaminationId)
                .filter(Objects::nonNull)
                .distinct()
                .toList();
        Map<Long, ExamInnerDTO> exams = examGateway.batch(examIds);
        LocalDateTime now = LocalDateTime.now();
        int n = 0;
        for (ExamExaminationRecord r : pending) {
            ExamInnerDTO exam = exams.get(r.getExaminationId());
            if (AnswerService.isExpired(r, exam, now) && autoSubmitService.submitOne(r.getId())) {
                n++;
            }
        }
        return n;
    }
}