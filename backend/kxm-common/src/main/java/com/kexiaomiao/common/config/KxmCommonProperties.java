package com.kexiaomiao.common.config;

import lombok.Data;
import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.cloud.context.config.annotation.RefreshScope;
import org.springframework.stereotype.Component;

/**
 * 平台级可调参数（Nacos 配置中心下发）。
 *
 * <p>设计口径：地址、密码、密钥这类"环境相关且敏感"的东西走环境变量（不落库、不进配置中心）；
 * 业务上会调、且改了希望立刻生效的参数（分页上限、AI 服务地址、超时）放 Nacos，
 * 配 {@code @RefreshScope} 后改完无需重启。
 *
 * <p>本地 {@code application.yml} 不写这些键，全部由 Nacos 的 {@code kxm-common.yaml} 提供，
 * 所以"接口读到的值"本身就是"配置中心是否生效"的证据。
 */
@Data
@Component
@RefreshScope
@ConfigurationProperties(prefix = "kxm.common")
public class KxmCommonProperties {

    /** 演示用欢迎语：用来肉眼确认配置中心下发成功 */
    private String welcome = "默认值（Nacos 未生效）";

    /** 分页单页上限，防止前端传 pageSize=999999 打穿数据库 */
    private int pageSizeMax = 100;

    /** Python AI 服务地址 */
    private String aiBaseUrl = "http://127.0.0.1:8000";

    /** 调 AI 服务的超时（毫秒） */
    private int aiTimeoutMs = 30000;

    /** 是否开启 AI 服务（关闭后业务侧走规则逻辑，弱网/答辩兜底用） */
    private boolean aiEnabled = true;

    /**
     * 登录图形验证码开关（Nacos 可热更新）：
     * true  = 必须带验证码，缺了直接 400「请输入验证码」；
     * false = 开发期默认：带验证码就必须校验通过，不带则跳过（兼容现有脚本/前端）。
     */
    private boolean captchaEnabled = false;
}
