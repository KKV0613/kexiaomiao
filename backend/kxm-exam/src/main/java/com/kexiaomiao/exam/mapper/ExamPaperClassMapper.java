package com.kexiaomiao.exam.mapper;

import com.baomidou.mybatisplus.core.mapper.BaseMapper;
import com.kexiaomiao.exam.entity.ExamPaperClass;
import org.apache.ibatis.annotations.Mapper;
import org.apache.ibatis.annotations.Param;
import org.apache.ibatis.annotations.Update;

import java.time.LocalDateTime;

@Mapper
public interface ExamPaperClassMapper extends BaseMapper<ExamPaperClass> {

    /**
     * 撤回后重新发布同一班级：表上有唯一键 uk_paper_class(examination_id, class_id)，
     * 逻辑删除的行仍占着唯一键，直接 insert 会 DuplicateKey。这里把已删的旧绑定行「复活」成有效绑定。
     * 返回 1 = 复活成功；0 = 没有可复活的已删行（说明是并发重复发布，按已绑定幂等跳过）。
     */
    @Update("UPDATE exam_paper_class SET is_deleted = 0, score_released = 0, score_release_time = NULL, "
            + "class_name = #{className}, update_time = #{now}, operator = #{operator} "
            + "WHERE examination_id = #{examId} AND class_id = #{classId} AND is_deleted = 1")
    int reviveDeleted(@Param("examId") Long examId, @Param("classId") Long classId,
                      @Param("className") String className, @Param("operator") String operator,
                      @Param("now") LocalDateTime now);
}