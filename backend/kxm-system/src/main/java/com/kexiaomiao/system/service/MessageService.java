package com.kexiaomiao.system.service;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.kexiaomiao.common.context.UserContext;
import com.kexiaomiao.common.exception.BizException;
import com.kexiaomiao.common.security.LoginUser;
import com.kexiaomiao.common.web.PageResult;
import com.kexiaomiao.system.dto.MessageVO;
import com.kexiaomiao.system.dto.SendMessageRequest;
import com.kexiaomiao.system.entity.SysMessage;
import com.kexiaomiao.system.entity.SysMessageRead;
import com.kexiaomiao.system.entity.SysMessageReceiver;
import com.kexiaomiao.system.mapper.SysMessageMapper;
import com.kexiaomiao.system.mapper.SysMessageReadMapper;
import com.kexiaomiao.system.mapper.SysMessageReceiverMapper;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDateTime;
import java.util.*;

/**
 * 站内消息（F8 / A2）：复用底座三表。
 * - sys_message          消息主体（标题/内容/发送人）
 * - sys_message_receiver 接收人（一条消息 × 每接收人一行）
 * - sys_message_read     已读记录（存在一行 = 已读，重复标已读幂等）
 *
 * 发送只走内部接口（/inner/message/send，服务间 Feign 调用，不经网关）；
 * 查询/已读按当前登录用户隔离，别人的消息永远不可见、不可标。
 */
@Service
@RequiredArgsConstructor
public class MessageService {

    private final SysMessageMapper messageMapper;
    private final SysMessageReceiverMapper receiverMapper;
    private final SysMessageReadMapper readMapper;

    // ---------------- 发送（内部） ----------------

    @Transactional(rollbackFor = Exception.class)
    public int send(SendMessageRequest req) {
        LinkedHashSet<Long> ids = new LinkedHashSet<>();
        if (req.getReceiverIds() != null) {
            for (Long id : req.getReceiverIds()) {
                if (id != null) {
                    ids.add(id);
                }
            }
        }
        if (ids.isEmpty()) {
            throw BizException.of("接收人不能为空");
        }
        String sender = req.getSender() == null || req.getSender().isBlank() ? "system" : req.getSender().trim();
        String tenant = UserContext.get() == null || UserContext.tenant() == null ? "" : UserContext.tenant();
        LocalDateTime now = LocalDateTime.now();

        SysMessage m = new SysMessage();
        m.setTitle(req.getTitle().trim());
        m.setContent(req.getContent().trim());
        m.setType(req.getType() == null ? 0 : req.getType());
        m.setSender(sender);
        m.setReceiverType(1);
        m.setStatus(1);
        m.setCreator(sender);
        m.setCreateTime(now);
        m.setOperator(sender);
        m.setUpdateTime(now);
        m.setIsDeleted(0);
        m.setTenantCode(tenant);
        messageMapper.insert(m);

        for (Long uid : ids) {
            SysMessageReceiver r = new SysMessageReceiver();
            r.setMessageId(m.getId());
            r.setReceiverId(uid);
            r.setType(0);
            r.setCreator(sender);
            r.setCreateTime(now);
            r.setOperator(sender);
            r.setUpdateTime(now);
            r.setIsDeleted(0);
            r.setTenantCode(tenant);
            receiverMapper.insert(r);
        }
        return ids.size();
    }

    // ---------------- 查询 / 已读（当前用户） ----------------

    public PageResult<MessageVO> page(long pageNum, long pageSize, Boolean unreadOnly) {
        Long me = UserContext.userId();
        long current = Math.max(1, pageNum);
        long size = pageSize < 1 ? 10 : Math.min(pageSize, 100);

        List<SysMessageReceiver> rows = receiverMapper.selectList(new LambdaQueryWrapper<SysMessageReceiver>()
                .eq(SysMessageReceiver::getReceiverId, me)
                .orderByDesc(SysMessageReceiver::getId));
        Set<Long> readIds = myReadIds(me);
        if (Boolean.TRUE.equals(unreadOnly)) {
            List<SysMessageReceiver> unread = new ArrayList<>();
            for (SysMessageReceiver r : rows) {
                if (!readIds.contains(r.getMessageId())) {
                    unread.add(r);
                }
            }
            rows = unread;
        }
        long total = rows.size();
        int from = (int) Math.min((long) rows.size(), (current - 1) * size);
        int to = (int) Math.min((long) rows.size(), from + size);
        List<SysMessageReceiver> slice = from >= to ? List.of() : rows.subList(from, to);
        if (slice.isEmpty()) {
            return PageResult.of(total, List.of(), current, size);
        }

        Map<Long, SysMessage> msgMap = new HashMap<>();
        for (SysMessage m : messageMapper.selectBatchIds(slice.stream().map(SysMessageReceiver::getMessageId).toList())) {
            msgMap.put(m.getId(), m);
        }
        List<MessageVO> list = new ArrayList<>();
        for (SysMessageReceiver r : slice) {
            SysMessage m = msgMap.get(r.getMessageId());
            if (m == null) {
                continue;
            }
            MessageVO vo = new MessageVO();
            vo.setId(m.getId());
            vo.setTitle(m.getTitle());
            vo.setContent(m.getContent());
            vo.setType(m.getType());
            vo.setSender(m.getSender());
            vo.setCreateTime(m.getCreateTime());
            vo.setRead(readIds.contains(m.getId()));
            list.add(vo);
        }
        return PageResult.of(total, list, current, size);
    }

    public int unreadCount() {
        Long me = UserContext.userId();
        List<SysMessageReceiver> rows = receiverMapper.selectList(new LambdaQueryWrapper<SysMessageReceiver>()
                .eq(SysMessageReceiver::getReceiverId, me));
        Set<Long> readIds = myReadIds(me);
        int n = 0;
        for (SysMessageReceiver r : rows) {
            if (!readIds.contains(r.getMessageId())) {
                n++;
            }
        }
        return n;
    }

    public void markRead(Long messageId) {
        LoginUser user = UserContext.require();
        Long me = user.getUserId();
        if (messageId == null) {
            throw BizException.of("消息不存在");
        }
        Long mine = receiverMapper.selectCount(new LambdaQueryWrapper<SysMessageReceiver>()
                .eq(SysMessageReceiver::getMessageId, messageId)
                .eq(SysMessageReceiver::getReceiverId, me));
        if (mine == null || mine == 0) {
            throw BizException.of("消息不存在");
        }
        Long already = readMapper.selectCount(new LambdaQueryWrapper<SysMessageRead>()
                .eq(SysMessageRead::getMessageId, messageId)
                .eq(SysMessageRead::getReceiverId, me));
        if (already != null && already > 0) {
            return; // 幂等
        }
        insertRead(messageId, user);
    }

    @Transactional(rollbackFor = Exception.class)
    public int markAllRead() {
        LoginUser user = UserContext.require();
        Long me = user.getUserId();
        List<SysMessageReceiver> rows = receiverMapper.selectList(new LambdaQueryWrapper<SysMessageReceiver>()
                .eq(SysMessageReceiver::getReceiverId, me));
        Set<Long> readIds = myReadIds(me);
        int n = 0;
        for (SysMessageReceiver r : rows) {
            if (!readIds.contains(r.getMessageId())) {
                insertRead(r.getMessageId(), user);
                readIds.add(r.getMessageId());
                n++;
            }
        }
        return n;
    }

    // ---------------- 内部 ----------------

    private Set<Long> myReadIds(Long me) {
        Set<Long> set = new HashSet<>();
        for (SysMessageRead r : readMapper.selectList(new LambdaQueryWrapper<SysMessageRead>()
                .eq(SysMessageRead::getReceiverId, me))) {
            set.add(r.getMessageId());
        }
        return set;
    }

    private void insertRead(Long messageId, LoginUser user) {
        LocalDateTime now = LocalDateTime.now();
        SysMessageRead r = new SysMessageRead();
        r.setMessageId(messageId);
        r.setReceiverId(user.getUserId());
        r.setCreator(user.getUsername() == null ? "system" : user.getUsername());
        r.setCreateTime(now);
        r.setOperator(user.getUsername() == null ? "system" : user.getUsername());
        r.setUpdateTime(now);
        r.setIsDeleted(0);
        r.setTenantCode(UserContext.tenant() == null ? "" : UserContext.tenant());
        readMapper.insert(r);
    }
}