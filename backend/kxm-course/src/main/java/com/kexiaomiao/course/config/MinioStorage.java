package com.kexiaomiao.course.config;

import com.kexiaomiao.common.exception.BizException;
import io.minio.BucketExistsArgs;
import io.minio.GetPresignedObjectUrlArgs;
import io.minio.MakeBucketArgs;
import io.minio.MinioClient;
import io.minio.PutObjectArgs;
import io.minio.RemoveObjectArgs;
import io.minio.http.Method;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

import java.io.InputStream;
import java.util.concurrent.TimeUnit;

/**
 * MinIO 对象存储封装（F4）。
 * - 只由服务端生成对象键，前端文件名只进库、不参与路径，天然挡掉 ../ 穿越。
 * - 给 Python 的永远是短时效预签名 URL，ak/sk 不出 Java 进程。
 */
@Slf4j
@Component
public class MinioStorage {

    private final MinioClient client;
    private final String bucket;

    public MinioStorage(@Value("${kxm.minio.endpoint:http://192.168.100.128:9100}") String endpoint,
                        @Value("${kxm.minio.access-key:kxm}") String accessKey,
                        @Value("${kxm.minio.secret-key:kxm123456}") String secretKey,
                        @Value("${kxm.minio.bucket:kxm-courseware}") String bucket) {
        this.client = MinioClient.builder().endpoint(endpoint).credentials(accessKey, secretKey).build();
        this.bucket = bucket;
        log.info("MinIO 初始化 endpoint={} bucket={}", endpoint, bucket);
    }

    public String bucket() {
        return bucket;
    }

    /** 懒建桶：VM 重启后 MinIO 先于本服务就绪也不会让首次上传失败 */
    public void ensureBucket() {
        try {
            if (!client.bucketExists(BucketExistsArgs.builder().bucket(bucket).build())) {
                client.makeBucket(MakeBucketArgs.builder().bucket(bucket).build());
                log.info("MinIO 创建桶 {}", bucket);
            }
        } catch (Exception e) {
            log.error("MinIO 桶检查失败：{}", e.getMessage());
            throw BizException.serviceUnavailable("对象存储暂不可用，请稍后重试");
        }
    }

    public void put(String objectKey, InputStream in, long size, String contentType) {
        ensureBucket();
        try {
            client.putObject(PutObjectArgs.builder()
                    .bucket(bucket)
                    .object(objectKey)
                    .stream(in, size, -1)
                    .contentType(contentType == null ? "application/octet-stream" : contentType)
                    .build());
        } catch (Exception e) {
            log.error("MinIO 上传失败 key={}：{}", objectKey, e.getMessage());
            throw BizException.serviceUnavailable("课件上传对象存储失败，请稍后重试");
        }
    }

    /** 下载用预签名（GET），默认 15 分钟 */
    public String presignGet(String objectKey, int minutes) {
        try {
            return client.getPresignedObjectUrl(GetPresignedObjectUrlArgs.builder()
                    .method(Method.GET)
                    .bucket(bucket)
                    .object(objectKey)
                    .expiry(minutes, TimeUnit.MINUTES)
                    .build());
        } catch (Exception e) {
            log.error("MinIO 预签名失败 key={}：{}", objectKey, e.getMessage());
            throw BizException.serviceUnavailable("获取课件下载地址失败");
        }
    }

    public void remove(String objectKey) {
        try {
            client.removeObject(RemoveObjectArgs.builder().bucket(bucket).object(objectKey).build());
        } catch (Exception e) {
            // 删对象失败不阻塞业务：记录已软删，对象由运维按前缀清理
            log.warn("MinIO 删除对象失败 key={}：{}", objectKey, e.getMessage());
        }
    }
}
