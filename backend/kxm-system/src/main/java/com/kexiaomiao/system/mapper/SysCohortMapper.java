package com.kexiaomiao.system.mapper;

import com.baomidou.mybatisplus.core.mapper.BaseMapper;
import com.kexiaomiao.system.entity.SysCohort;
import org.apache.ibatis.annotations.Mapper;
import org.apache.ibatis.annotations.Param;
import org.apache.ibatis.annotations.Select;

import java.util.List;

@Mapper
public interface SysCohortMapper extends BaseMapper<SysCohort> {

    /** 取某个角色下的全部用户 id（用于「教师下拉」/「学生列表」按角色过滤） */
    @Select("SELECT u.id FROM sys_user u " +
            "JOIN sys_user_role ur ON ur.user_id = u.id AND ur.is_deleted = 0 " +
            "JOIN sys_role r ON r.id = ur.role_id AND r.is_deleted = 0 " +
            "WHERE r.role_code = #{roleCode} AND u.is_deleted = 0")
    List<Long> selectUserIdsByRole(@Param("roleCode") String roleCode);
}