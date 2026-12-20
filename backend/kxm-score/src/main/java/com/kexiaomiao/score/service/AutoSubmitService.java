package com.kexiaomiao.score.service;

import lombok.extern.slf4j.Slf4j;
import org.springframework.context.annotation.Lazy;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

/**
 * R3 自动收卷的执行器：用 REQUIRES_NEW 独立事务调用 AnswerService.submitBySystem。
 *
 * <p>为什么要独立事务：学生再次开考时如果先自动收卷旧卷、随后因「作答次数已用完」被拒，
 * 外层 start 事务回滚不能把已经完成的收卷一起回滚掉。
 */
@Slf4j
@Service
public class AutoSubmitService {

    private final AnswerService answerService;

    public AutoSubmitService(@Lazy AnswerService answerService) {
        this.answerService = answerService;
    }

    @Transactional(propagation = Propagation.REQUIRES_NEW, rollbackFor = Exception.class)
    public boolean submitOne(Long recordId) {
        try {
            return answerService.submitBySystem(recordId);
        } catch (Exception e) {
            log.warn("自动收卷失败 recordId={} : {}", recordId, e.getMessage());
            return false;
        }
    }
}