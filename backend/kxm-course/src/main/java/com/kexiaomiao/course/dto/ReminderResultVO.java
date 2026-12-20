package com.kexiaomiao.course.dto;

import lombok.Data;

import java.util.ArrayList;
import java.util.List;

/** 课前提醒执行结果（管理员手动触发 / 定时任务自检都用它） */
@Data
public class ReminderResultVO {

    private String checkedAt;
    /** 本次扫描到「今天 + 该时刻命中」的时间段数 */
    private int slots;
    /** 实际发出提醒的条数（一条授课的一个时间段算一条） */
    private int sent;
    private List<Item> items = new ArrayList<>();

    @Data
    public static class Item {
        private Long teachingId;
        private String courseName;
        private String cohortName;
        private String weekdayName;
        private String sections;
        private String room;
        private String startTime;
        private int teacherCount;
        private int studentCount;
        private String note;
    }
}