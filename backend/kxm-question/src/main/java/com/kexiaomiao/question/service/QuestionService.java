package com.kexiaomiao.question.service;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.baomidou.mybatisplus.core.conditions.update.LambdaUpdateWrapper;
import com.baomidou.mybatisplus.extension.plugins.pagination.Page;
import com.kexiaomiao.common.context.UserContext;
import com.kexiaomiao.common.exception.BizException;
import com.kexiaomiao.common.web.PageResult;
import com.kexiaomiao.common.web.Result;
import com.kexiaomiao.question.client.ExamRefClient;
import com.kexiaomiao.question.dto.QuestionVO;
import com.kexiaomiao.question.dto.SubjectSaveRequest;
import com.kexiaomiao.question.entity.*;
import com.kexiaomiao.question.mapper.*;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDateTime;
import java.util.*;
import java.util.concurrent.ThreadLocalRandom;
import java.util.stream.Collectors;

/**
 * 题库服务：五种题型统一成一个 QuestionVO 视图。
 * 底座是「一题型一张表 + exam_subjects 索引表」，这里保留该设计（迁移成本最低），
 * 只在服务层做归一，前端不用关心题目落在哪张表。
 *
 * <p>注意：不同题型表的主键各自自增，同一个 id 可能同时存在于多个题型表，
 * 所有按题型定位的读写（尤其是索引表与选择题子表）都必须带 type 一起判断。
 */
@Service
@RequiredArgsConstructor
public class QuestionService {

    public static final int TYPE_CHOICE = 0;
    public static final int TYPE_SHORT_ANSWER = 1;
    public static final int TYPE_JUDGEMENT = 2;
    public static final int TYPE_MULTI_CHOICE = 3;
    public static final int TYPE_FILL_BLANK = 4;

    private final ExamSubjectChoiceMapper choiceMapper;
    private final ExamSubjectOptionMapper optionMapper;
    private final ExamSubjectJudgementMapper judgementMapper;
    private final ExamSubjectShortAnswerMapper shortAnswerMapper;
    private final ExamSubjectFillBlankMapper fillBlankMapper;
    private final ExamSubjectCategoryMapper categoryMapper;
    private final ExamSubjectIndexMapper indexMapper;
    private final ExamRefClient examRefClient;

    // ---------------------------------------------------------------- 读

    /** 按题目 id 批量装载（试卷、作答、复盘共用）。返回 subjectId -> VO，调用方自行排序。 */
    public Map<Long, QuestionVO> load(Collection<Long> subjectIds) {
        if (subjectIds == null || subjectIds.isEmpty()) {
            return Collections.emptyMap();
        }
        List<Long> ids = subjectIds.stream().filter(Objects::nonNull).distinct().toList();
        List<ExamSubjectIndex> indexes = indexMapper.selectList(
                new LambdaQueryWrapper<ExamSubjectIndex>().in(ExamSubjectIndex::getSubjectId, ids));

        Map<Long, Integer> typeMap = new HashMap<>();
        for (ExamSubjectIndex idx : indexes) {
            typeMap.put(idx.getSubjectId(), idx.getType());
        }

        Map<Long, QuestionVO> result = new HashMap<>();
        Map<Integer, List<Long>> grouped = new HashMap<>();
        for (Long id : ids) {
            // 索引缺失时按单选题兜底（底座历史数据里选择题最多）
            grouped.computeIfAbsent(typeMap.getOrDefault(id, TYPE_CHOICE), k -> new ArrayList<>()).add(id);
        }
        grouped.forEach((type, list) -> {
            for (QuestionVO vo : loadOfType(type, list)) {
                result.put(vo.getId(), vo);
            }
        });
        return result;
    }

    /** 装载时是否带答案与解析（学生作答不能带） */
    public Map<Long, QuestionVO> load(Collection<Long> subjectIds, boolean withAnswer) {
        Map<Long, QuestionVO> map = load(subjectIds);
        if (!withAnswer) {
            map.values().forEach(vo -> {
                vo.setAnswer(null);
                vo.setAnalysis(null);
            });
        }
        return map;
    }

    /** 取单题（按题型 + id，自增主键下必须成对定位） */
    public QuestionVO get(int type, Long id) {
        validateType(type);
        if (id == null) {
            return null;
        }
        return loadOfType(type, List.of(id)).stream().findFirst().orElse(null);
    }

    /** 取单题，不存在直接抛业务异常（对外详情 / 编辑前校验用） */
    public QuestionVO require(int type, Long id) {
        QuestionVO vo = get(type, id);
        if (vo == null) {
            throw BizException.of("题目不存在");
        }
        return vo;
    }

    /** 按题型批量装载（对外暴露，供试卷/作答按 (type,id) 精确取题） */
    public List<QuestionVO> loadOfType(int type, List<Long> ids) {
        if (ids == null || ids.isEmpty()) {
            return List.of();
        }
        switch (type) {
            case TYPE_CHOICE:
            case TYPE_MULTI_CHOICE: {
                List<ExamSubjectChoice> rows = choiceMapper.selectBatchIds(ids);
                // choices_type 必须与请求题型一致，避免单选/多选同 id 互相串题
                rows = rows.stream()
                        .filter(r -> {
                            int rowType = r.getChoicesType() != null && r.getChoicesType() == TYPE_MULTI_CHOICE
                                    ? TYPE_MULTI_CHOICE : TYPE_CHOICE;
                            return rowType == type;
                        })
                        .toList();
                if (rows.isEmpty()) {
                    return List.of();
                }
                List<Long> rowIds = rows.stream().map(ExamSubjectChoice::getId).toList();
                Map<Long, List<ExamSubjectOption>> options = optionMapper.selectList(
                                new LambdaQueryWrapper<ExamSubjectOption>()
                                        .in(ExamSubjectOption::getSubjectChoicesId, rowIds)
                                        .orderByAsc(ExamSubjectOption::getSort))
                        .stream().collect(Collectors.groupingBy(ExamSubjectOption::getSubjectChoicesId));
                return rows.stream().map(r -> {
                    QuestionVO vo = new QuestionVO();
                    vo.setId(r.getId());
                    vo.setType(type);
                    vo.setTypeName(QuestionVO.typeName(type));
                    vo.setCategoryId(r.getCategoryId());
                    vo.setSubjectName(r.getSubjectName());
                    vo.setScore(r.getScore() == null ? 5 : r.getScore());
                    vo.setLevel(r.getLevel());
                    vo.setAnswer(r.getAnswer());
                    vo.setAnalysis(r.getAnalysis());
                    vo.setOptions(options.getOrDefault(r.getId(), Collections.emptyList()).stream()
                            .map(o -> {
                                QuestionVO.OptionVO ov = new QuestionVO.OptionVO();
                                ov.setId(o.getId());
                                ov.setOptionName(o.getOptionName());
                                ov.setOptionContent(o.getOptionContent());
                                return ov;
                            }).toList());
                    return vo;
                }).toList();
            }
            case TYPE_JUDGEMENT:
                return judgementMapper.selectBatchIds(ids).stream().map(r ->
                        base(r.getId(), TYPE_JUDGEMENT, r.getCategoryId(), r.getSubjectName(),
                                r.getScore(), r.getLevel(), r.getAnswer(), r.getAnalysis())).toList();
            case TYPE_FILL_BLANK:
                return fillBlankMapper.selectBatchIds(ids).stream().map(r ->
                        base(r.getId(), TYPE_FILL_BLANK, r.getCategoryId(), r.getSubjectName(),
                                r.getScore(), r.getLevel(), r.getAnswer(), r.getAnalysis())).toList();
            case TYPE_SHORT_ANSWER:
                return shortAnswerMapper.selectBatchIds(ids).stream().map(r ->
                        base(r.getId(), TYPE_SHORT_ANSWER, r.getCategoryId(), r.getSubjectName(),
                                r.getScore(), r.getLevel(), r.getAnswer(), r.getAnalysis())).toList();
            default:
                throw BizException.of("不支持的题型：" + type);
        }
    }

    private QuestionVO base(Long id, int type, Long categoryId, String name, Integer score,
                            Integer level, String answer, String analysis) {
        QuestionVO vo = new QuestionVO();
        vo.setId(id);
        vo.setType(type);
        vo.setTypeName(QuestionVO.typeName(type));
        vo.setCategoryId(categoryId);
        vo.setSubjectName(name);
        vo.setScore(score == null ? 5 : score);
        vo.setLevel(level);
        vo.setAnswer(answer);
        vo.setAnalysis(analysis);
        return vo;
    }

    /** 题库分页（教师端）：按题型逐表分页，兼容底座一题型一张表的结构 */
    public PageResult<QuestionVO> page(int type, long pageNum, long pageSize, String keyword) {
        validateType(type);
        List<QuestionVO> records;
        long total;
        boolean hasKeyword = keyword != null && !keyword.isBlank();
        switch (type) {
            case TYPE_CHOICE:
            case TYPE_MULTI_CHOICE: {
                Page<ExamSubjectChoice> page = new Page<>(pageNum, pageSize);
                LambdaQueryWrapper<ExamSubjectChoice> w = new LambdaQueryWrapper<ExamSubjectChoice>()
                        .eq(ExamSubjectChoice::getChoicesType, type)
                        .like(hasKeyword, ExamSubjectChoice::getSubjectName, keyword)
                        .orderByDesc(ExamSubjectChoice::getId);
                Page<ExamSubjectChoice> r = choiceMapper.selectPage(page, w);
                records = loadOfType(type, r.getRecords().stream().map(ExamSubjectChoice::getId).toList());
                total = r.getTotal();
                break;
            }
            case TYPE_JUDGEMENT: {
                Page<ExamSubjectJudgement> page = new Page<>(pageNum, pageSize);
                LambdaQueryWrapper<ExamSubjectJudgement> w = new LambdaQueryWrapper<ExamSubjectJudgement>()
                        .like(hasKeyword, ExamSubjectJudgement::getSubjectName, keyword)
                        .orderByDesc(ExamSubjectJudgement::getId);
                Page<ExamSubjectJudgement> r = judgementMapper.selectPage(page, w);
                total = r.getTotal();
                records = loadOfType(TYPE_JUDGEMENT, r.getRecords().stream().map(ExamSubjectJudgement::getId).toList());
                break;
            }
            case TYPE_FILL_BLANK: {
                Page<ExamSubjectFillBlank> page = new Page<>(pageNum, pageSize);
                LambdaQueryWrapper<ExamSubjectFillBlank> w = new LambdaQueryWrapper<ExamSubjectFillBlank>()
                        .like(hasKeyword, ExamSubjectFillBlank::getSubjectName, keyword)
                        .orderByDesc(ExamSubjectFillBlank::getId);
                Page<ExamSubjectFillBlank> r = fillBlankMapper.selectPage(page, w);
                total = r.getTotal();
                records = loadOfType(TYPE_FILL_BLANK, r.getRecords().stream().map(ExamSubjectFillBlank::getId).toList());
                break;
            }
            case TYPE_SHORT_ANSWER: {
                Page<ExamSubjectShortAnswer> page = new Page<>(pageNum, pageSize);
                LambdaQueryWrapper<ExamSubjectShortAnswer> w = new LambdaQueryWrapper<ExamSubjectShortAnswer>()
                        .like(hasKeyword, ExamSubjectShortAnswer::getSubjectName, keyword)
                        .orderByDesc(ExamSubjectShortAnswer::getId);
                Page<ExamSubjectShortAnswer> r = shortAnswerMapper.selectPage(page, w);
                total = r.getTotal();
                records = loadOfType(TYPE_SHORT_ANSWER, r.getRecords().stream().map(ExamSubjectShortAnswer::getId).toList());
                break;
            }
            default:
                throw BizException.of("不支持的题型：" + type);
        }
        return PageResult.of(total, records, pageNum, pageSize);
    }

    public List<ExamSubjectCategory> categories(int type) {
        return categoryMapper.selectList(new LambdaQueryWrapper<ExamSubjectCategory>()
                .eq(type >= 0, ExamSubjectCategory::getType, type)
                .orderByAsc(ExamSubjectCategory::getSort));
    }

    // ---------------------------------------------------------------- 写

    @Transactional(rollbackFor = Exception.class)
    public Long save(SubjectSaveRequest req) {
        int type = req.getType() == null ? TYPE_CHOICE : req.getType();
        validateType(type);
        validatePayload(type, req.getOptions());
        int score = req.getScore() == null ? 5 : req.getScore();
        long id;
        switch (type) {
            case TYPE_CHOICE:
            case TYPE_MULTI_CHOICE: {
                ExamSubjectChoice c = new ExamSubjectChoice();
                c.setCategoryId(req.getCategoryId());
                c.setSubjectName(req.getSubjectName().trim());
                c.setChoicesType(type);
                c.setAnswer(req.getAnswer().trim());
                c.setScore(score);
                c.setAnalysis(req.getAnalysis());
                c.setLevel(req.getLevel() == null ? 1 : req.getLevel());
                c.setSort(100);
                fill(c);
                choiceMapper.insert(c);
                id = c.getId();
                insertOptions(id, req.getOptions());
                break;
            }
            case TYPE_JUDGEMENT: {
                ExamSubjectJudgement j = new ExamSubjectJudgement();
                j.setCategoryId(req.getCategoryId());
                j.setSubjectName(req.getSubjectName().trim());
                j.setAnswer(req.getAnswer().trim());
                j.setScore(score);
                j.setAnalysis(req.getAnalysis());
                j.setLevel(req.getLevel() == null ? 1 : req.getLevel());
                j.setSort(100);
                fill(j);
                judgementMapper.insert(j);
                id = j.getId();
                break;
            }
            case TYPE_FILL_BLANK: {
                ExamSubjectFillBlank f = new ExamSubjectFillBlank();
                f.setCategoryId(req.getCategoryId());
                f.setSubjectName(req.getSubjectName().trim());
                f.setAnswer(req.getAnswer().trim());
                f.setScore(score);
                f.setAnalysis(req.getAnalysis());
                f.setLevel(req.getLevel() == null ? 1 : req.getLevel());
                f.setSort(100);
                fill(f);
                fillBlankMapper.insert(f);
                id = f.getId();
                break;
            }
            case TYPE_SHORT_ANSWER: {
                ExamSubjectShortAnswer s = new ExamSubjectShortAnswer();
                s.setCategoryId(req.getCategoryId());
                s.setSubjectName(req.getSubjectName().trim());
                s.setAnswer(req.getAnswer().trim());
                s.setScore(score);
                s.setAnalysis(req.getAnalysis());
                s.setLevel(req.getLevel() == null ? 1 : req.getLevel());
                s.setJudgeType(0);
                s.setSort(100);
                fill(s);
                shortAnswerMapper.insert(s);
                id = s.getId();
                break;
            }
            default:
                throw BizException.of("不支持的题型：" + type);
        }

        // 维护索引表，让试卷只需存 subject_id
        ExamSubjectIndex index = new ExamSubjectIndex();
        index.setType(type);
        index.setCategoryId(req.getCategoryId());
        index.setSubjectId(id);
        index.setSort(100);
        fill(index);
        indexMapper.insert(index);
        return id;
    }

    /**
     * 编辑题目：原地更新，不改变 id / 题型，试卷与历史记录继续指向同一道题。
     * 已被任意未删除试卷（草稿或已发布）引用时拒绝编辑，避免组卷内容/参考答案中途变化。
     */
    @Transactional(rollbackFor = Exception.class)
    public QuestionVO update(int type, Long id, SubjectSaveRequest req) {
        validateType(type);
        if (req.getType() != null && req.getType() != type) {
            throw BizException.of("不能修改题目题型");
        }
        validatePayload(type, req.getOptions());
        QuestionVO existing = require(type, id);
        if (isReferenced(type, id)) {
            throw BizException.of("题目已被试卷引用，不能修改");
        }
        int score = req.getScore() == null
                ? (existing.getScore() == null ? 5 : existing.getScore()) : req.getScore();
        int level = req.getLevel() == null
                ? (existing.getLevel() == null ? 1 : existing.getLevel()) : req.getLevel();
        String operator = currentOperator();
        LocalDateTime now = LocalDateTime.now();
        String name = req.getSubjectName().trim();
        String answer = req.getAnswer().trim();

        switch (type) {
            case TYPE_CHOICE:
            case TYPE_MULTI_CHOICE: {
                int rows = choiceMapper.update(null, new LambdaUpdateWrapper<ExamSubjectChoice>()
                        .eq(ExamSubjectChoice::getId, id)
                        .eq(ExamSubjectChoice::getChoicesType, type)
                        .set(ExamSubjectChoice::getCategoryId, req.getCategoryId())
                        .set(ExamSubjectChoice::getSubjectName, name)
                        .set(ExamSubjectChoice::getAnswer, answer)
                        .set(ExamSubjectChoice::getScore, score)
                        .set(ExamSubjectChoice::getAnalysis, req.getAnalysis())
                        .set(ExamSubjectChoice::getLevel, level)
                        .set(ExamSubjectChoice::getOperator, operator)
                        .set(ExamSubjectChoice::getUpdateTime, now));
                if (rows == 0) {
                    throw BizException.of("题目不存在");
                }
                // options 为 null 表示本次不改选项；显式传数组（含空数组）则整体替换
                if (req.getOptions() != null) {
                    optionMapper.delete(new LambdaQueryWrapper<ExamSubjectOption>()
                            .eq(ExamSubjectOption::getSubjectChoicesId, id));
                    insertOptions(id, req.getOptions());
                }
                break;
            }
            case TYPE_JUDGEMENT: {
                int rows = judgementMapper.update(null, new LambdaUpdateWrapper<ExamSubjectJudgement>()
                        .eq(ExamSubjectJudgement::getId, id)
                        .set(ExamSubjectJudgement::getCategoryId, req.getCategoryId())
                        .set(ExamSubjectJudgement::getSubjectName, name)
                        .set(ExamSubjectJudgement::getAnswer, answer)
                        .set(ExamSubjectJudgement::getScore, score)
                        .set(ExamSubjectJudgement::getAnalysis, req.getAnalysis())
                        .set(ExamSubjectJudgement::getLevel, level)
                        .set(ExamSubjectJudgement::getOperator, operator)
                        .set(ExamSubjectJudgement::getUpdateTime, now));
                if (rows == 0) {
                    throw BizException.of("题目不存在");
                }
                break;
            }
            case TYPE_FILL_BLANK: {
                int rows = fillBlankMapper.update(null, new LambdaUpdateWrapper<ExamSubjectFillBlank>()
                        .eq(ExamSubjectFillBlank::getId, id)
                        .set(ExamSubjectFillBlank::getCategoryId, req.getCategoryId())
                        .set(ExamSubjectFillBlank::getSubjectName, name)
                        .set(ExamSubjectFillBlank::getAnswer, answer)
                        .set(ExamSubjectFillBlank::getScore, score)
                        .set(ExamSubjectFillBlank::getAnalysis, req.getAnalysis())
                        .set(ExamSubjectFillBlank::getLevel, level)
                        .set(ExamSubjectFillBlank::getOperator, operator)
                        .set(ExamSubjectFillBlank::getUpdateTime, now));
                if (rows == 0) {
                    throw BizException.of("题目不存在");
                }
                break;
            }
            case TYPE_SHORT_ANSWER: {
                int rows = shortAnswerMapper.update(null, new LambdaUpdateWrapper<ExamSubjectShortAnswer>()
                        .eq(ExamSubjectShortAnswer::getId, id)
                        .set(ExamSubjectShortAnswer::getCategoryId, req.getCategoryId())
                        .set(ExamSubjectShortAnswer::getSubjectName, name)
                        .set(ExamSubjectShortAnswer::getAnswer, answer)
                        .set(ExamSubjectShortAnswer::getScore, score)
                        .set(ExamSubjectShortAnswer::getAnalysis, req.getAnalysis())
                        .set(ExamSubjectShortAnswer::getLevel, level)
                        .set(ExamSubjectShortAnswer::getOperator, operator)
                        .set(ExamSubjectShortAnswer::getUpdateTime, now));
                if (rows == 0) {
                    throw BizException.of("题目不存在");
                }
                break;
            }
            default:
                throw BizException.of("不支持的题型：" + type);
        }

        // 索引表按 (subject_id, type) 精准更新分类，避免同 id 跨题型误伤
        indexMapper.update(null, new LambdaUpdateWrapper<ExamSubjectIndex>()
                .eq(ExamSubjectIndex::getSubjectId, id)
                .eq(ExamSubjectIndex::getType, type)
                .set(ExamSubjectIndex::getCategoryId, req.getCategoryId()));
        return require(type, id);
    }

    @Transactional(rollbackFor = Exception.class)
    public void delete(int type, Long id) {
        validateType(type);
        QuestionVO existing = require(type, id);
        if (isReferenced(type, id)) {
            throw BizException.of("题目已被试卷引用，不能删除");
        }
        int rows;
        switch (type) {
            case TYPE_CHOICE, TYPE_MULTI_CHOICE -> {
                rows = choiceMapper.deleteById(id);
                if (rows > 0) {
                    optionMapper.delete(new LambdaQueryWrapper<ExamSubjectOption>()
                            .eq(ExamSubjectOption::getSubjectChoicesId, id));
                }
            }
            case TYPE_SHORT_ANSWER -> rows = shortAnswerMapper.deleteById(id);
            case TYPE_JUDGEMENT -> rows = judgementMapper.deleteById(id);
            case TYPE_FILL_BLANK -> rows = fillBlankMapper.deleteById(id);
            default -> throw BizException.of("不支持的题型：" + type);
        }
        if (rows == 0) {
            throw BizException.of("题目不存在");
        }
        // 索引表必须带 type 一起删；同 id 可能存在于其它题型表
        indexMapper.delete(new LambdaQueryWrapper<ExamSubjectIndex>()
                .eq(ExamSubjectIndex::getSubjectId, id)
                .eq(ExamSubjectIndex::getType, type));
    }

    /** 随机抽一批同题型题目 id（组卷用）。count 大于题量时返回全部，不打乱调用方逻辑 */
    public List<Long> randomIds(int type, int count) {
        validateType(type);
        int limit = Math.max(1, count);
        List<Long> ids = new ArrayList<>();
        switch (type) {
            case TYPE_CHOICE, TYPE_MULTI_CHOICE -> choiceMapper.selectList(
                            new LambdaQueryWrapper<ExamSubjectChoice>()
                                    .eq(ExamSubjectChoice::getChoicesType, type)
                                    .last("limit " + (limit * 4)))
                    .forEach(c -> ids.add(c.getId()));
            case TYPE_JUDGEMENT -> judgementMapper.selectList(
                            new LambdaQueryWrapper<ExamSubjectJudgement>()
                                    .last("limit " + (limit * 4)))
                    .forEach(r -> ids.add(r.getId()));
            case TYPE_FILL_BLANK -> fillBlankMapper.selectList(
                            new LambdaQueryWrapper<ExamSubjectFillBlank>()
                                    .last("limit " + (limit * 4)))
                    .forEach(r -> ids.add(r.getId()));
            case TYPE_SHORT_ANSWER -> shortAnswerMapper.selectList(
                            new LambdaQueryWrapper<ExamSubjectShortAnswer>()
                                    .last("limit " + (limit * 4)))
                    .forEach(r -> ids.add(r.getId()));
            default -> throw BizException.of("不支持的题型：" + type);
        }
        if (ids.isEmpty()) {
            return List.of();
        }
        Collections.shuffle(ids, ThreadLocalRandom.current());
        return ids.stream().limit(limit).toList();
    }

    /** 题库概览：每种题型各多少题（首页/题库页顶部统计） */
    public Map<String, Object> stats() {
        Map<String, Object> map = new LinkedHashMap<>();
        map.put("single", choiceMapper.selectCount(new LambdaQueryWrapper<ExamSubjectChoice>()
                .eq(ExamSubjectChoice::getChoicesType, TYPE_CHOICE)));
        map.put("multiple", choiceMapper.selectCount(new LambdaQueryWrapper<ExamSubjectChoice>()
                .eq(ExamSubjectChoice::getChoicesType, TYPE_MULTI_CHOICE)));
        map.put("judgement", judgementMapper.selectCount(null));
        map.put("fillBlank", fillBlankMapper.selectCount(null));
        map.put("shortAnswer", shortAnswerMapper.selectCount(null));
        map.put("total", choiceMapper.selectCount(null) + judgementMapper.selectCount(null)
                + fillBlankMapper.selectCount(null) + shortAnswerMapper.selectCount(null));
        return map;
    }

    // ---------------------------------------------------------------- 校验与内部工具

    private void validateType(int type) {
        if (type < TYPE_CHOICE || type > TYPE_FILL_BLANK) {
            throw BizException.of("不支持的题型：" + type);
        }
    }

    /** 业务层兜底校验（@Valid 已拦空串；这里防空白串/越界/选项不合法等异常输入） */
    private void validatePayload(int type, List<SubjectSaveRequest.OptionItem> options) {
        if (type == TYPE_CHOICE || type == TYPE_MULTI_CHOICE) {
            if (options != null) {
                if (options.isEmpty()) {
                    throw BizException.of("选择题选项不能为空");
                }
                for (SubjectSaveRequest.OptionItem item : options) {
                    if (item == null || item.getOptionContent() == null || item.getOptionContent().isBlank()) {
                        throw BizException.of("选项内容不能为空");
                    }
                }
            }
        }
    }

    private void insertOptions(long subjectId, List<SubjectSaveRequest.OptionItem> options) {
        if (options == null) {
            return;
        }
        int i = 0;
        for (SubjectSaveRequest.OptionItem item : options) {
            ExamSubjectOption o = new ExamSubjectOption();
            o.setSubjectChoicesId(subjectId);
            o.setOptionName(item.getOptionName() == null || item.getOptionName().isBlank()
                    ? String.valueOf((char) ('A' + i)) : item.getOptionName().trim());
            o.setOptionContent(item.getOptionContent().trim());
            o.setSort(++i);
            fill(o);
            optionMapper.insert(o);
        }
    }

    private boolean isReferenced(int type, Long id) {
        try {
            Result<Boolean> r = examRefClient.subjectReferenced(type, id);
            return r != null && Boolean.TRUE.equals(r.getData());
        } catch (Exception e) {
            // 失败关闭：无法确认是否被试卷引用时，不允许改/删题目，避免破坏试卷一致性
            throw BizException.of("无法校验题目引用关系，请稍后重试");
        }
    }

    private String currentOperator() {
        return UserContext.get() == null ? "system" : UserContext.get().getUsername();
    }

    private void fill(BaseAudit entity) {
        String operator = currentOperator();
        String tenant = UserContext.get() == null ? "" : UserContext.tenant();
        entity.setCreator(operator);
        entity.setOperator(operator);
        entity.setTenantCode(tenant);
        entity.setIsDeleted(0);
    }
}