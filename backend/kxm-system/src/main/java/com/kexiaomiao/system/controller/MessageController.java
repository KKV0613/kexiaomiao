package com.kexiaomiao.system.controller;

import com.kexiaomiao.common.web.PageResult;
import com.kexiaomiao.common.web.Result;
import com.kexiaomiao.system.dto.MessageVO;
import com.kexiaomiao.system.service.MessageService;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.*;

import java.util.Map;

/**
 * 站内消息（F8 / A2）：所有登录用户只看/只标自己的消息。
 * - GET  /system/message/page           分页（unreadOnly=true 只看未读）
 * - GET  /system/message/unread-count   未读数
 * - PUT  /system/message/{id}/read      标一条已读（幂等；不是自己的消息 → 1000 消息不存在）
 * - PUT  /system/message/read-all       全部标已读
 */
@RestController
@RequestMapping("/system/message")
@RequiredArgsConstructor
public class MessageController {

    private final MessageService messageService;

    @GetMapping("/page")
    public Result<PageResult<MessageVO>> page(@RequestParam(defaultValue = "1") long pageNum,
                                              @RequestParam(defaultValue = "10") long pageSize,
                                              @RequestParam(required = false) Boolean unreadOnly) {
        return Result.ok(messageService.page(pageNum, pageSize, unreadOnly));
    }

    @GetMapping("/unread-count")
    public Result<Map<String, Object>> unreadCount() {
        return Result.ok(Map.of("count", messageService.unreadCount()));
    }

    @PutMapping("/{id}/read")
    public Result<Void> markRead(@PathVariable Long id) {
        messageService.markRead(id);
        return Result.ok();
    }

    @PutMapping("/read-all")
    public Result<Map<String, Object>> markAllRead() {
        return Result.ok(Map.of("updated", messageService.markAllRead()));
    }
}