package com.kexiaomiao.auth.mapper;

import com.baomidou.mybatisplus.core.mapper.BaseMapper;
import com.kexiaomiao.auth.entity.SysUserAuth;
import org.apache.ibatis.annotations.Mapper;
import org.apache.ibatis.annotations.Param;
import org.apache.ibatis.annotations.Insert;
import org.apache.ibatis.annotations.Select;
import org.apache.ibatis.annotations.Update;

import java.util.List;

@Mapper
public interface SysUserAuthMapper extends BaseMapper<SysUserAuth> {

    /** 该用户的角色 code 列表 */
    @Select("""
            SELECT r.role_code
              FROM sys_role r
              JOIN sys_user_role ur ON ur.role_id = r.id
             WHERE ur.user_id = #{userId}
               AND ur.is_deleted = 0
               AND r.is_deleted = 0
               AND r.status = 0
            """)
    List<String> selectRoleCodes(@Param("userId") Long userId);

    @Select("SELECT id FROM sys_role WHERE role_code = #{code} AND is_deleted = 0 LIMIT 1")
    Long selectRoleId(@Param("code") String code);

    @Insert("INSERT INTO sys_user_role(user_id, role_id, creator, create_time, operator, update_time, is_deleted, tenant_code) VALUES(#{userId}, #{roleId}, #{creator}, NOW(), #{creator}, NOW(), 0, #{tenant})")
    int insertUserRole(@Param("userId") Long userId, @Param("roleId") Long roleId, @Param("creator") String creator, @Param("tenant") String tenant);

    @Update("UPDATE sys_user_auths SET credential = #{credential}, update_time = NOW() WHERE user_id = #{userId} AND identity_type = 1 AND is_deleted = 0")
    int updatePassword(@Param("userId") Long userId, @Param("credential") String credential);
}