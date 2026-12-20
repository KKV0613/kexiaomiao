package com.kexiaomiao.system.mapper;

import com.baomidou.mybatisplus.core.mapper.BaseMapper;
import com.kexiaomiao.system.entity.SysUserAuth;
import org.apache.ibatis.annotations.Mapper;
import org.apache.ibatis.annotations.Param;
import org.apache.ibatis.annotations.Update;

@Mapper
public interface SysUserAuthMapper extends BaseMapper<SysUserAuth> {
    @Update("UPDATE sys_user_auths SET credential = #{credential}, update_time = NOW() WHERE user_id = #{userId} AND identity_type = 1 AND is_deleted = 0")
    int updatePassword(@Param("userId") Long userId, @Param("credential") String credential);
}
