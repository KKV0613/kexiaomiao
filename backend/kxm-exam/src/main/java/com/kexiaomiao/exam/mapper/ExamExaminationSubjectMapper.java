package com.kexiaomiao.exam.mapper;

import com.baomidou.mybatisplus.core.mapper.BaseMapper;
import com.kexiaomiao.exam.entity.ExamExaminationSubject;
import org.apache.ibatis.annotations.Delete;
import org.apache.ibatis.annotations.Mapper;
import org.apache.ibatis.annotations.Param;

@Mapper
public interface ExamExaminationSubjectMapper extends BaseMapper<ExamExaminationSubject> {

    /**
     * 编辑草稿时物理清理该卷的旧题目关联：
     * 表上有唯一索引 idx_examination_id_sort(examination_id, sort)，逻辑删除的行仍占着 (卷id, sort)，
     * 直接逻辑删再按 sort=1..n 重新插入会撞唯一键 DuplicateKey。草稿没有作答记录，直接物理删除最干净。
     */
    @Delete("DELETE FROM exam_examination_subject WHERE examination_id = #{examId}")
    int deletePhysicallyByExamId(@Param("examId") Long examId);
}