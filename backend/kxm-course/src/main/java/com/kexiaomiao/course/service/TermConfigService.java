package com.kexiaomiao.course.service;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.kexiaomiao.common.exception.BizException;
import com.kexiaomiao.course.dto.TermConfigSaveRequest;
import com.kexiaomiao.course.dto.TermConfigVO;
import com.kexiaomiao.course.entity.CourseTermConfig;
import com.kexiaomiao.course.mapper.CourseTermConfigMapper;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;

import java.time.DayOfWeek;
import java.time.LocalDate;
import java.time.ZoneId;
import java.time.temporal.ChronoUnit;
import java.time.temporal.TemporalAdjusters;
import java.util.ArrayList;
import java.util.List;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * 学期起始日配置（R2.6）。
 *
 * <p>把「第几周」的推算从写死的启发式改成可配置：
 * <ul>
 *   <li>管理员在「教务管理 → 学期设置」为每个学期配置第 1 周起始日（填第 1 周任意一天，按该周周一算第 1 周）；</li>
 *   <li>没配置的学期，回退到默认启发式：第一学期 9 月 1 日、第二学期次年 2 月 23 日；</li>
 *   <li>课前提醒 / 单双周判断都走 {@link #weekOf(String, LocalDate)}。</li>
 * </ul>
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class TermConfigService {

    private static final ZoneId ZONE = ZoneId.of("Asia/Shanghai");
    private static final Pattern TERM_PATTERN = Pattern.compile("(\\d{4})-(\\d{4})-([12])");
    /** 超过这个天数就不再认为属于该学期（避免配置写错导致离谱周次） */
    private static final int MAX_TERM_DAYS = 400;

    private final CourseTermConfigMapper mapper;

    // ---------------- 管理端 CRUD ----------------

    public List<TermConfigVO> list() {
        List<CourseTermConfig> rows = mapper.selectList(new LambdaQueryWrapper<CourseTermConfig>()
                .orderByDesc(CourseTermConfig::getTerm));
        List<TermConfigVO> out = new ArrayList<>();
        LocalDate today = LocalDate.now(ZONE);
        for (CourseTermConfig c : rows) {
            out.add(toVO(c, today));
        }
        return out;
    }

    /** 按学期 upsert：已存在则更新起始日和备注，不存在则新增 */
    public TermConfigVO save(TermConfigSaveRequest req) {
        String term = req.getTerm().trim();
        LocalDate start = req.getStartDate();
        CourseTermConfig exist = mapper.selectOne(new LambdaQueryWrapper<CourseTermConfig>()
                .eq(CourseTermConfig::getTerm, term)
                .last("LIMIT 1"));
        if (exist == null) {
            CourseTermConfig c = new CourseTermConfig();
            c.setTerm(term);
            c.setStartDate(start);
            c.setRemark(req.getRemark());
            mapper.insert(c);
            exist = mapper.selectById(c.getId());
        } else {
            exist.setStartDate(start);
            exist.setRemark(req.getRemark());
            mapper.updateById(exist);
            exist = mapper.selectById(exist.getId());
        }
        return toVO(exist, LocalDate.now(ZONE));
    }

    public void delete(Long id) {
        if (mapper.selectById(id) == null) {
            throw new BizException("学期配置不存在");
        }
        mapper.deleteById(id);
    }

    // ---------------- 周次推算 ----------------

    /**
     * 学期第 1 周的周一：优先取配置；没配置则用启发式（第一学期 9/1、第二学期次年 2/23）所在周的周一。
     * 学期格式不认识返回 null。
     */
    public LocalDate week1MondayOf(String term) {
        if (term == null || term.isBlank()) {
            return null;
        }
        String t = term.trim();
        CourseTermConfig cfg = null;
        try {
            cfg = mapper.selectOne(new LambdaQueryWrapper<CourseTermConfig>()
                    .eq(CourseTermConfig::getTerm, t)
                    .last("LIMIT 1"));
        } catch (Exception e) {
            log.warn("读取学期配置失败 term={}：{}", t, e.getMessage());
        }
        LocalDate base;
        if (cfg != null && cfg.getStartDate() != null) {
            base = cfg.getStartDate();
        } else {
            Matcher m = TERM_PATTERN.matcher(t);
            if (!m.matches()) {
                return null;
            }
            int y1;
            try {
                y1 = Integer.parseInt(m.group(1));
            } catch (NumberFormatException e) {
                return null;
            }
            base = "1".equals(m.group(3)) ? LocalDate.of(y1, 9, 1) : LocalDate.of(y1 + 1, 2, 23);
        }
        return base.with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY));
    }

    /**
     * 给定日期属于该学期的第几周（周一为一周开始，第 1 周从 week1Monday 起算）。
     * 学期不认识、日期早于第 1 周、或超过 400 天，返回 -1。
     */
    public int weekOf(String term, LocalDate date) {
        if (date == null) {
            return -1;
        }
        LocalDate monday = week1MondayOf(term);
        if (monday == null) {
            return -1;
        }
        long days = ChronoUnit.DAYS.between(monday, date);
        if (days < 0 || days > MAX_TERM_DAYS) {
            return -1;
        }
        return (int) (days / 7) + 1;
    }

    private TermConfigVO toVO(CourseTermConfig c, LocalDate today) {
        TermConfigVO vo = new TermConfigVO();
        vo.setId(c.getId());
        vo.setTerm(c.getTerm());
        vo.setStartDate(c.getStartDate());
        vo.setRemark(c.getRemark());
        vo.setUpdateTime(c.getUpdateTime());
        LocalDate monday = c.getStartDate() == null ? null
                : c.getStartDate().with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY));
        vo.setWeek1Monday(monday);
        int w = weekOf(c.getTerm(), today);
        vo.setCurrentWeek(w > 0 ? w : null);
        return vo;
    }
}