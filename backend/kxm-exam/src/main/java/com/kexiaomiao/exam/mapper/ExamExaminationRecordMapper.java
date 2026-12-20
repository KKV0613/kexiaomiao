package com.kexiaomiao.exam.mapper;

import org.apache.ibatis.annotations.Mapper;
import org.apache.ibatis.annotations.Param;
import org.apache.ibatis.annotations.Select;

import java.util.List;

/**
 * 作答记录只读查询（记录表由 kxm-score 负责写入，exam 侧仅在删除试卷前做存在性检查、撤回前查是否已有人开考）。
 */
@Mapper
public interface ExamExaminationRecordMapper {

    @Select("SELECT COUNT(*) FROM exam_examination_record WHERE examination_id = #{examId} AND is_deleted = 0")
    long countByExamId(@Param("examId") Long examId);

    /** R3 撤回校验：某班这些学生里，是否已经有人开考（有任意作答记录） */
    @Select("<script>"
            + "SELECT COUNT(*) FROM exam_examination_record WHERE examination_id = #{examId} AND is_deleted = 0 "
            + "AND user_id IN <foreach collection='userIds' item='u' open='(' separator=',' close=')'>#{u}</foreach>"
            + "</script>")
    long countByExamAndUsers(@Param("examId") Long examId, @Param("userIds") List<Long> userIds);
}