package com.kexiaomiao.course.service;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.kexiaomiao.course.client.MessageClient;
import com.kexiaomiao.course.client.SystemCohortClient;
import com.kexiaomiao.course.dto.MessageSendRequest;
import com.kexiaomiao.course.dto.ReminderResultVO;
import com.kexiaomiao.course.dto.TeachingSlot;
import com.kexiaomiao.course.entity.CourseClassMember;
import com.kexiaomiao.course.entity.CourseReminderLog;
import com.kexiaomiao.course.entity.CourseTeaching;
import com.kexiaomiao.course.mapper.CourseClassMemberMapper;
import com.kexiaomiao.course.mapper.CourseReminderLogMapper;
import com.kexiaomiao.course.mapper.CourseTeachingMapper;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.LocalTime;
import java.time.ZoneId;
import java.time.format.DateTimeFormatter;
import java.util.ArrayList;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;

/**
 * 课前提醒（R2.5）：按排课的时间段，在开课前 10 分钟给「上课教师 + 本行政班学生」发站内消息。
 *
 * <p>规则：
 * <ul>
 *   <li>节次固定上课时间：1-2 节 08:00 / 3-4 节 10:00 / 5-6 节 14:00 / 7-8 节 16:00 / 9-10 节 19:00；</li>
 *   <li>只在「开课前 10 分钟那一分钟窗口」触发（定时任务每分钟扫一次），一节课只提醒一次（course_reminder_log 唯一键兜底）；</li>
 *   <li>周次判断：第几周由 {@link TermConfigService#weekOf(String, LocalDate)} 计算——管理员在「教务管理 → 学期设置」配置的学期起始日优先，没配置时回退到启发式（第一学期 9/1、第二学期次年 2/23）；支持 1-16周 / 1-16周（单）/ 1-16周（双）；学期格式不认识时不做周次过滤；</li>
 *   <li>收件人：授课教师 + 该行政班全部学生（教学班已加入的成员取并集去重）。</li>
 * </ul>
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class CourseReminderService {

    private static final ZoneId ZONE = ZoneId.of("Asia/Shanghai");
    private static final int REMIND_MINUTES_BEFORE = 10;
    private static final String SENDER = "课小喵";
    private static final ObjectMapper JSON = new ObjectMapper();
    private static final String[] WEEKDAY_NAMES = {"", "周一", "周二", "周三", "周四", "周五", "周六", "周日"};
    private static final DateTimeFormatter HHMM = DateTimeFormatter.ofPattern("HH:mm");
    private static final DateTimeFormatter DT = DateTimeFormatter.ofPattern("yyyy-MM-dd HH:mm");

    /** 节次 → 上课时间（演示用固定作息；后续可挪到 sys_config） */
    private static final Map<String, LocalTime> SECTION_START = Map.of(
            "1-2", LocalTime.of(8, 0),
            "3-4", LocalTime.of(10, 0),
            "5-6", LocalTime.of(14, 0),
            "7-8", LocalTime.of(16, 0),
            "9-10", LocalTime.of(19, 0));

    private final CourseTeachingMapper teachingMapper;
    private final CourseClassMemberMapper classMemberMapper;
    private final CourseReminderLogMapper logMapper;
    private final SystemCohortClient systemClient;
    private final MessageClient messageClient;
    private final TermConfigService termConfigService;

    /** 每分钟扫一次：命中「开课前 10 分钟」窗口就发提醒 */
    @Scheduled(cron = "0 * * * * ?")
    public void tick() {
        try {
            ReminderResultVO r = scan(LocalDateTime.now(ZONE), false);
            if (r.getSent() > 0) {
                log.info("课前提醒已发送 {} 条（扫描 {} 个时间段）", r.getSent(), r.getSlots());
            }
        } catch (Exception e) {
            log.warn("课前提醒定时任务执行失败：{}", e.getMessage());
        }
    }

    /** 管理员手动触发：force=true 时忽略「10 分钟窗口」，当天该时间段的课都会发一次（已发过的不重复） */
    public ReminderResultVO runNow(LocalDateTime at, boolean force) {
        return scan(at == null ? LocalDateTime.now(ZONE) : at, force);
    }

    private ReminderResultVO scan(LocalDateTime at, boolean force) {
        ReminderResultVO out = new ReminderResultVO();
        out.setCheckedAt(at.format(DT));
        LocalDate date = at.toLocalDate();
        LocalTime now = at.toLocalTime();
        int weekday = date.getDayOfWeek().getValue();

        List<CourseTeaching> teachings = teachingMapper.selectList(new LambdaQueryWrapper<>());
        for (CourseTeaching t : teachings) {
            for (TeachingSlot slot : parseSlots(t.getSlotsJson())) {
                if (slot.getWeekday() == null || slot.getWeekday() != weekday) {
                    continue;
                }
                LocalTime start = SECTION_START.get(slot.getSections());
                if (start == null) {
                    continue;
                }
                out.setSlots(out.getSlots() + 1);
                // 时间窗：开课前 10 分钟 ~ 上课时刻（定时任务每分钟一次，天然只命中一次）
                if (!force) {
                    LocalTime remindFrom = start.minusMinutes(REMIND_MINUTES_BEFORE);
                    if (now.isBefore(remindFrom) || !now.isBefore(start)) {
                        continue;
                    }
                }
                if (!weekMatched(t.getTerm(), date, slot.getWeeks())) {
                    continue;
                }
                ReminderResultVO.Item item = remindOne(t, slot, start, date);
                if (item != null) {
                    out.getItems().add(item);
                    out.setSent(out.getSent() + 1);
                }
            }
        }
        return out;
    }

    private ReminderResultVO.Item remindOne(CourseTeaching t, TeachingSlot slot, LocalTime start, LocalDate date) {
        String slotKey = slot.getWeekday() + "-" + slot.getSections();
        // 先占坑去重：唯一键冲突说明这一节今天已经提醒过
        CourseReminderLog claim = new CourseReminderLog();
        claim.setTeachingId(t.getId());
        claim.setSlotKey(slotKey);
        claim.setRemindDate(date);
        claim.setCourseName(t.getCourseName());
        claim.setCohortName(t.getCohortName());
        claim.setReceiverCount(0);
        claim.setCreateTime(LocalDateTime.now(ZONE));
        try {
            logMapper.insert(claim);
        } catch (DuplicateKeyException dup) {
            return null;
        }

        ReminderResultVO.Item item = new ReminderResultVO.Item();
        item.setTeachingId(t.getId());
        item.setCourseName(t.getCourseName());
        item.setCohortName(t.getCohortName());
        item.setWeekdayName(WEEKDAY_NAMES[slot.getWeekday()]);
        item.setSections(slot.getSections());
        item.setRoom(slot.getRoom());
        item.setStartTime(start.format(HHMM));

        Set<Long> students = new LinkedHashSet<>();
        try {
            var r = systemClient.studentIds(t.getCohortId());
            if (r != null && r.getData() != null) {
                students.addAll(r.getData());
            }
        } catch (Exception e) {
            log.warn("取行政班学生失败 cohortId={}：{}", t.getCohortId(), e.getMessage());
        }
        if (t.getClassId() != null) {
            try {
                List<CourseClassMember> members = classMemberMapper.selectList(new LambdaQueryWrapper<CourseClassMember>()
                        .eq(CourseClassMember::getClassId, t.getClassId()));
                for (CourseClassMember m : members) {
                    students.add(m.getUserId());
                }
            } catch (Exception e) {
                log.warn("取教学班成员失败 classId={}：{}", t.getClassId(), e.getMessage());
            }
        }

        String room = slot.getRoom() == null || slot.getRoom().isBlank() ? "教室待定" : slot.getRoom();
        int sentTeachers = 0;
        int sentStudents = 0;
        try {
            if (t.getTeacherId() != null) {
                MessageSendRequest req = new MessageSendRequest();
                req.setTitle("上课提醒｜" + t.getCourseName());
                req.setContent(trim("你教的《" + t.getCourseName() + "》（" + nvl(t.getCohortName())
                        + "）将在 " + REMIND_MINUTES_BEFORE + " 分钟后（" + start.format(HHMM) + "）上课，教室：" + room
                        + "，本班 " + students.size() + " 人。"));
                req.setType(0);
                req.setSender(SENDER);
                req.setReceiverIds(List.of(t.getTeacherId()));
                messageClient.send(req);
                sentTeachers = 1;
            }
            if (!students.isEmpty()) {
                MessageSendRequest req = new MessageSendRequest();
                req.setTitle("上课提醒｜" + t.getCourseName());
                req.setContent(trim("你的《" + t.getCourseName() + "》将在 " + REMIND_MINUTES_BEFORE + " 分钟后（"
                        + start.format(HHMM) + "）上课，教室：" + room + "。记得带好课本，提前到教室～"));
                req.setType(0);
                req.setSender(SENDER);
                req.setReceiverIds(new ArrayList<>(students));
                messageClient.send(req);
                sentStudents = students.size();
            }
        } catch (Exception e) {
            // 发送失败：把占坑记录删掉，下一分钟还能重试
            logMapper.deleteById(claim.getId());
            log.warn("课前提醒发送失败 teachingId={}：{}", t.getId(), e.getMessage());
            item.setNote("发送失败：" + e.getMessage());
            return item;
        }

        CourseReminderLog upd = new CourseReminderLog();
        upd.setId(claim.getId());
        upd.setReceiverCount(sentTeachers + sentStudents);
        logMapper.updateById(upd);
        item.setTeacherCount(sentTeachers);
        item.setStudentCount(sentStudents);
        return item;
    }

    // ---------------- 周次 / 时间段解析 ----------------

    private static List<TeachingSlot> parseSlots(String json) {
        if (json == null || json.isBlank()) {
            return List.of();
        }
        try {
            List<TeachingSlot> list = JSON.readValue(json, new TypeReference<List<TeachingSlot>>() {
            });
            return list == null ? List.of() : list;
        } catch (Exception e) {
            return List.of();
        }
    }

    /** 周次是否匹配：解析「1-16」「1-16周（单）」「1-8周」；学期格式不认识时不做过滤 */
    boolean weekMatched(String term, LocalDate date, String weeks) {
        int week = termConfigService.weekOf(term, date);
        if (week <= 0) {
            return true;
        }
        if (weeks == null || weeks.isBlank()) {
            return true;
        }
        String w = weeks.replace("周", "");
        int parity = 0;
        if (w.contains("单")) {
            parity = 1;
        } else if (w.contains("双")) {
            parity = 2;
        }
        String digits = w.replaceAll("[^0-9\\-]", "");
        if (digits.isEmpty()) {
            return true;
        }
        int start = 1;
        int end = 30;
        String[] parts = digits.split("-");
        try {
            start = Integer.parseInt(parts[0]);
            if (parts.length > 1 && !parts[1].isEmpty()) {
                end = Integer.parseInt(parts[1]);
            }
        } catch (NumberFormatException e) {
            return true;
        }
        if (week < start || week > end) {
            return false;
        }
        if (parity == 1 && week % 2 == 0) {
            return false;
        }
        return parity != 2 || week % 2 != 0;
    }

    private static String nvl(String s) {
        return s == null ? "" : s;
    }

    private static String trim(String s) {
        return s.length() <= 240 ? s : s.substring(0, 237) + "...";
    }
}