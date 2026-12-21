package com.kexiaomiao.score.service;

import com.kexiaomiao.score.support.QuestionType;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.util.List;

import static org.junit.jupiter.api.Assertions.*;

/**
 * P1-5 纯逻辑单测：判分规则（规则判分，不依赖 Spring / 数据库 / 网络）。
 * 覆盖单选、多选、判断（同义词）、填空（多空/全角/大小写/空数不一致）、异常输入（null/空串/非法答案）。
 */
class AnswerServiceJudgeTest {

    // isCorrect 不访问任何 mapper/gateway，可以传 null 依赖直接测纯逻辑（R5-2/R5-3 新增依赖同样传 null）
    private final AnswerService service = new AnswerService(null, null, null, null, null, null, null, null, null, null);

    @Test
    @DisplayName("单选：大小写/首尾空格/选项顺序不影响判分；错选不得分")
    void singleChoice() {
        assertTrue(service.isCorrect(QuestionType.CHOICE, "C", "C"));
        assertTrue(service.isCorrect(QuestionType.CHOICE, "c", "C"));
        assertTrue(service.isCorrect(QuestionType.CHOICE, "  C  ", "C"));
        assertFalse(service.isCorrect(QuestionType.CHOICE, "A", "C"));
        assertFalse(service.isCorrect(QuestionType.CHOICE, "", ""));
        assertFalse(service.isCorrect(QuestionType.CHOICE, "   ", "   "));
    }

    @Test
    @DisplayName("多选：字母顺序/分隔符/空格不敏感；漏选或多选不得分")
    void multiChoice() {
        assertTrue(service.isCorrect(QuestionType.MULTI_CHOICE, "AC", "CA"));
        assertTrue(service.isCorrect(QuestionType.MULTI_CHOICE, "A,C", "AC"));
        assertTrue(service.isCorrect(QuestionType.MULTI_CHOICE, "a c", "AC"));
        assertTrue(service.isCorrect(QuestionType.MULTI_CHOICE, "C，A", "AC"));
        assertTrue(service.isCorrect(QuestionType.MULTI_CHOICE, "A、C", "AC"));
        assertFalse(service.isCorrect(QuestionType.MULTI_CHOICE, "A", "AC"));
        assertFalse(service.isCorrect(QuestionType.MULTI_CHOICE, "AB", "AC"));
        assertFalse(service.isCorrect(QuestionType.MULTI_CHOICE, "ACD", "AC"));
    }

    @Test
    @DisplayName("判断：1/0 与 对/错、true/false、是/否、T/F、yes/no 同义；相反答案不得分")
    void judgementSynonyms() {
        List<String> trues = List.of("1", "true", "TRUE", "对", "正确", "T", "yes", "是", " 对 ");
        List<String> falses = List.of("0", "false", "False", "错", "错误", "F", "no", "否", " 错 ");
        for (String s : trues) {
            assertTrue(service.isCorrect(QuestionType.JUDGEMENT, s, "1"), "true synonym: " + s);
            assertTrue(service.isCorrect(QuestionType.JUDGEMENT, s, "对"), "true synonym right=对: " + s);
            assertFalse(service.isCorrect(QuestionType.JUDGEMENT, s, "0"), "true vs false: " + s);
        }
        for (String s : falses) {
            assertTrue(service.isCorrect(QuestionType.JUDGEMENT, s, "0"), "false synonym: " + s);
            assertTrue(service.isCorrect(QuestionType.JUDGEMENT, s, "错"), "false synonym right=错: " + s);
            assertFalse(service.isCorrect(QuestionType.JUDGEMENT, s, "1"), "false vs true: " + s);
        }
    }

    @Test
    @DisplayName("判断：非法答案词（maybe/2/空）即使学生原样输入也不得判对")
    void judgementInvalidNeverCorrect() {
        assertFalse(service.isCorrect(QuestionType.JUDGEMENT, "maybe", "maybe"));
        assertFalse(service.isCorrect(QuestionType.JUDGEMENT, "MAYBE", "maybe"));
        assertFalse(service.isCorrect(QuestionType.JUDGEMENT, "2", "2"));
        assertFalse(service.isCorrect(QuestionType.JUDGEMENT, "", ""));
        assertFalse(service.isCorrect(QuestionType.JUDGEMENT, "1", "maybe"));
    }

    @Test
    @DisplayName("填空：逐空对齐，trim+忽略大小写+容忍全角竖线；空数不一致不得分")
    void fillBlank() {
        assertTrue(service.isCorrect(QuestionType.FILL_BLANK, "北京|上海", "北京|上海"));
        assertTrue(service.isCorrect(QuestionType.FILL_BLANK, " 北京 | 上海 ", "北京|上海"));
        assertTrue(service.isCorrect(QuestionType.FILL_BLANK, "北京｜上海", "北京|上海"));
        assertTrue(service.isCorrect(QuestionType.FILL_BLANK, "beijing|Shanghai", "Beijing|shanghai"));
        assertFalse(service.isCorrect(QuestionType.FILL_BLANK, "北京", "北京|上海"));
        assertFalse(service.isCorrect(QuestionType.FILL_BLANK, "北京|上海|广州", "北京|上海"));
        assertFalse(service.isCorrect(QuestionType.FILL_BLANK, "上海|北京", "北京|上海"));
        assertFalse(service.isCorrect(QuestionType.FILL_BLANK, "北京|", "北京|上海"));
        assertFalse(service.isCorrect(QuestionType.FILL_BLANK, "", ""));
        assertFalse(service.isCorrect(QuestionType.FILL_BLANK, "|", "|"));
    }

    @Test
    @DisplayName("主观题/未知题型/null 参数：规则判分一律不得分（主观题走复核队列）")
    void unsupportedAndNulls() {
        assertFalse(service.isCorrect(QuestionType.SHORT_ANSWER, "要点一；要点二", "要点一；要点二"));
        assertFalse(service.isCorrect(9, "A", "A"));
        assertFalse(service.isCorrect(null, "A", "A"));
        assertFalse(service.isCorrect(QuestionType.CHOICE, null, "A"));
        assertFalse(service.isCorrect(QuestionType.CHOICE, "A", null));
        assertFalse(service.isCorrect(QuestionType.CHOICE, "A", ""));
        assertFalse(service.isCorrect(QuestionType.CHOICE, "A", "   "));
    }

    @Test
    @DisplayName("QuestionType.name：五题型编码与未知/null 映射")
    void questionTypeName() {
        assertEquals("单选题", QuestionType.name(0));
        assertEquals("简答题", QuestionType.name(1));
        assertEquals("判断题", QuestionType.name(2));
        assertEquals("多选题", QuestionType.name(3));
        assertEquals("填空题", QuestionType.name(4));
        assertEquals("未知", QuestionType.name(5));
        assertEquals("未知", QuestionType.name(null));
    }
}