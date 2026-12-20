package com.kexiaomiao.score.mapper;

import org.apache.ibatis.annotations.Mapper;
import org.apache.ibatis.annotations.Param;
import org.apache.ibatis.annotations.Update;

import java.time.LocalDateTime;

/** R5-3 成绩发布：写回 exam_paper_class.score_released / score_release_time（与 kxm-exam 共用 kxm_exam 库） */
@Mapper
public interface ScoreConsoleMapper {

    @Update("UPDATE exam_paper_class SET score_released = #{released}, score_release_time = #{time}, update_time = NOW() "
            + "WHERE examination_id = #{examId} AND class_id = #{classId} AND is_deleted = 0")
    int updateRelease(@Param("examId") Long examId, @Param("classId") Long classId,
                      @Param("released") int released, @Param("time") LocalDateTime time);
}