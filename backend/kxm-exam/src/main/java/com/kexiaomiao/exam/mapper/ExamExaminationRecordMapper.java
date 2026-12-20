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

    /** 学生端试卷列表：一次取当前学生在这些卷上的作答记录摘要（标注已完成 / 作答中） */
    @Select("<script>"
            + "SELECT id AS recordId, examination_id AS examId, submit_status AS submitStatus "
            + "FROM exam_examination_record WHERE is_deleted = 0 AND user_id = #{userId} "
            + "AND examination_id IN <foreach collection='examIds' item='e' open='(' separator=',' close=')'>#{e}</foreach> "
            + "ORDER BY id DESC"
            + "</script>")
    List<com.kexiaomiao.exam.dto.StudentRecordBrief> listMyRecordBriefs(@Param("userId") Long userId,
                                                                       @Param("examIds") List<Long> examIds);
}