# infra —— F1 基础设施部署说明

三件基础设施都部署在 VM `192.168.100.128`（Ubuntu 26.04），Windows 侧直接按 IP 访问。

| 组件 | 方式 | 端口 | 账号 |
|---|---|---|---|
| Qdrant | `docker-compose.infra.yml` | 6333 / 6334 | 无 |
| RocketMQ (namesrv + broker) | `docker-compose.infra.yml` | 9876 / 10909 / 10911 / 10912 | 无 |
| MinIO | **systemd + 原生二进制**（`minio.service`） | 9100 / 9101 | `kxm / kxm123456` |

## 首次部署

```bash
# 把 infra 目录传到 VM
scp -r infra root@192.168.100.128:/opt/kxm-infra

# VM 上执行
cd /opt/kxm-infra
mkdir -p data/qdrant data/rocketmq/store data/rocketmq/logs
chown -R 3000:3000 data/rocketmq      # 关键：broker 以 uid 3000 运行
docker compose -f docker-compose.infra.yml up -d

# MinIO（只需一次）
curl -L -o /usr/local/bin/minio https://dl.minio.org.cn/server/minio/release/linux-amd64/minio
chmod +x /usr/local/bin/minio
cp minio.service /etc/systemd/system/
systemctl daemon-reload && systemctl enable --now minio
```

## 日常启停

```bash
docker compose -f docker-compose.infra.yml up -d
docker compose -f docker-compose.infra.yml down      # MinIO 不受影响
systemctl status|restart minio
```

## 已知坑

1. **MinIO 不要用 Docker Hub 镜像**：`minio/minio` 已下架（`pull access denied`），`quay.io/minio/minio` 在本网络 401。用 `minio.service` 里的二进制方案。
2. **RocketMQ broker 起不来且日志是 NullPointerException**：几乎都是挂载目录属主问题，`chown -R 3000:3000 data/rocketmq` 后重启即可。
3. **broker.conf 里 `brokerIP1` 必须是 192.168.100.128**：否则 Java 客户端拿到容器内网地址，连接超时。
4. **VM IP 变动**：`broker.conf` 与 `docker-compose.infra.yml` 里的 IP、`docs/infra-check.ps1` 的 `-Vm` 参数三处要一起改。
5. **80 端口已被 nginx-server 占用**，Nginx 反代复用该容器，不要再起新的。

## 自检

```powershell
powershell -File ..\docs\infra-check.ps1            # 默认 192.168.100.128，6 项
```