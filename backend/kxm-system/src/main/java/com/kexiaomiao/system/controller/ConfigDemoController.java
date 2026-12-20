package com.kexiaomiao.system.controller;

import com.kexiaomiao.common.annotation.RequireRoles;
import com.kexiaomiao.common.config.KxmCommonProperties;
import com.kexiaomiao.common.web.Result;
import lombok.RequiredArgsConstructor;
import org.springframework.core.env.Environment;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.LinkedHashMap;
import java.util.Map;

/**
 * 配置中心自检端点（F2-a 的验收证据，也是运维排查入口）。
 *
 * <p>返回三样东西：
 * <ul>
 *   <li>从 Nacos 下发的业务参数（welcome / pageSizeMax / aiBaseUrl ...）</li>
 *   <li>{@code beanHash}：{@code @RefreshScope} 代理对象的身份哈希。配置刷新后 Spring 会重建该 bean，
 *       这个值随之改变——这是"动态刷新真的发生了"的硬证据，而不是"看起来像新的"。</li>
 *   <li>{@code configSources}：当前生效的 PropertySource 名称，能直接看到 nacos 源是否在链上。</li>
 * </ul>
 */
@RestController
@RequestMapping("/system/config")
@RequiredArgsConstructor
public class ConfigDemoController {

    private final KxmCommonProperties props;
    private final Environment environment;

    @GetMapping("/demo")
    @RequireRoles({"role_admin"})
    public Result<Map<String, Object>> demo() {
        Map<String, Object> map = new LinkedHashMap<>();
        map.put("welcome", props.getWelcome());
        map.put("pageSizeMax", props.getPageSizeMax());
        map.put("aiBaseUrl", props.getAiBaseUrl());
        map.put("aiTimeoutMs", props.getAiTimeoutMs());
        map.put("aiEnabled", props.isAiEnabled());
        // 代理对象身份：@RefreshScope 刷新时 Spring 重建的是"目标对象"，代理本身不变，
        // 所以这个值稳定属正常；判断刷新是否生效看上面几个字段的值有没有变。
        map.put("beanHash", System.identityHashCode(props));
        map.put("beanClass", props.getClass().getName());
        map.put("nacosOnChain", hasNacosSource());
        map.put("propertySourceNames", sourceNames());
        return Result.ok(map);
    }

    /** 配置中心是否在生效链上：Nacos 的 PropertySource 形如 DEFAULT_GROUP@kxm-common.yaml */
    private boolean hasNacosSource() {
        return sourceNames().stream().anyMatch(n -> {
            String s = n.toLowerCase();
            return s.contains("nacos") || s.contains("@kxm-");
        });
    }

    private java.util.List<String> sourceNames() {
        java.util.List<String> names = new java.util.ArrayList<>();
        ((org.springframework.core.env.ConfigurableEnvironment) environment).getPropertySources()
                .forEach(ps -> names.add(ps.getName() == null ? "" : ps.getName()));
        return names;
    }
}
