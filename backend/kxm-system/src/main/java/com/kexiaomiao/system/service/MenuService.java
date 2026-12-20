package com.kexiaomiao.system.service;

import com.kexiaomiao.api.dto.MenuVO;
import com.kexiaomiao.system.entity.SysMenu;
import com.kexiaomiao.system.mapper.SysMenuMapper;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;

import java.util.ArrayList;
import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

@Service
@RequiredArgsConstructor
public class MenuService {

    private static final long ROOT_PARENT_ID = -1L;

    private final SysMenuMapper menuMapper;

    public List<MenuVO> routesOf(Long userId) {
        List<SysMenu> menus = menuMapper.selectByUserId(userId);
        return buildTree(menus);
    }

    private List<MenuVO> buildTree(List<SysMenu> flat) {
        List<MenuVO> nodes = flat.stream().map(this::toVO).toList();
        Map<Long, MenuVO> index = new LinkedHashMap<>();
        nodes.forEach(n -> index.put(n.getId(), n));

        List<MenuVO> roots = new ArrayList<>();
        for (MenuVO node : nodes) {
            Long parentId = node.getParentId();
            if (parentId == null || parentId == ROOT_PARENT_ID || !index.containsKey(parentId)) {
                roots.add(node);
            } else {
                index.get(parentId).getChildren().add(node);
            }
        }
        sortRecursively(roots);
        return roots;
    }

    private void sortRecursively(List<MenuVO> list) {
        list.sort(Comparator.comparing(m -> {
            try {
                return Integer.parseInt(m.getSort());
            } catch (Exception e) {
                return Integer.MAX_VALUE;
            }
        }));
        list.forEach(m -> sortRecursively(m.getChildren()));
    }

    private MenuVO toVO(SysMenu m) {
        return MenuVO.builder()
                .id(m.getId())
                .name(m.getName())
                .permission(m.getPermission())
                .path(m.getPath())
                .component(m.getComponent())
                .parentId(m.getParentId())
                .icon(m.getIcon())
                .type(m.getType())
                .sort(m.getSort())
                .hideMenu(m.getHideMenu() != null && m.getHideMenu() == 1)
                .build();
    }
}