package com.kexiaomiao.system.mapper;

import com.baomidou.mybatisplus.core.mapper.BaseMapper;
import com.kexiaomiao.system.entity.SysMenu;
import org.apache.ibatis.annotations.Mapper;
import org.apache.ibatis.annotations.Param;
import org.apache.ibatis.annotations.Select;

import java.util.List;

@Mapper
public interface SysMenuMapper extends BaseMapper<SysMenu> {

    /**
     * 按用户取菜单。注意底座数据里 sys_role_menu.is_deleted 存在 NULL（历史数据），
     * 因此这里用 COALESCE 判定，避免 NULL 被当成"已删除"导致菜单缺项。
     */
    @Select("""
            SELECT DISTINCT m.*
              FROM sys_menu m
              JOIN sys_role_menu rm ON rm.menu_id = m.id AND COALESCE(rm.is_deleted, 0) = 0
              JOIN sys_user_role ur ON ur.role_id = rm.role_id AND COALESCE(ur.is_deleted, 0) = 0
             WHERE ur.user_id = #{userId}
               AND COALESCE(m.is_deleted, 0) = 0
             ORDER BY m.parent_id, m.sort
            """)
    List<SysMenu> selectByUserId(@Param("userId") Long userId);
}