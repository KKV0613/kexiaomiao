package com.kexiaomiao.system.service;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.kexiaomiao.common.context.UserContext;
import com.kexiaomiao.common.exception.BizException;
import com.kexiaomiao.system.dto.ImportResultVO;
import com.kexiaomiao.system.entity.*;
import com.kexiaomiao.system.mapper.*;
import lombok.RequiredArgsConstructor;
import org.apache.poi.ss.usermodel.*;
import org.apache.poi.xssf.usermodel.XSSFWorkbook;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.web.multipart.MultipartFile;

import java.io.ByteArrayOutputStream;
import java.io.InputStream;
import java.time.LocalDateTime;
import java.util.*;

/**
 * R2 教务 Excel 导入 / 学生账号管理（仅管理员）：
 * - 学生导入：学号(纯数字) + 姓名 + 年级 + 专业 + 班级 [+ 学院 + 手机号]，自动建行政班、建账号、初始密码 kxm123456
 * - 教师导入：工号(T/L 开头) + 姓名 + 学院 [+ 手机号 + 密码]，初始密码 kxm123456
 */
@Service
@RequiredArgsConstructor
public class EduImportService {

    public static final String DEFAULT_PASSWORD = "kxm123456";

    private final SysUserMapper userMapper;
    private final SysUserAuthMapper authMapper;
    private final SysUserRoleMapper userRoleMapper;
    private final SysRoleMapper roleMapper;
    private final SysCohortMapper cohortMapper;
    private final PasswordEncoder passwordEncoder;

    private static final String[] STUDENT_HEADERS = {"学号", "姓名", "年级", "专业", "班级", "学院", "手机号"};
    private static final String[] STUDENT_EXAMPLE = {"23301401", "赵一鸣", "23级", "软件工程", "23级软件工程4班", "计算机学院", "13800000001"};
    private static final String[] TEACHER_HEADERS = {"工号", "姓名", "学院", "手机号", "密码"};
    private static final String[] TEACHER_EXAMPLE = {"T30105", "周老师", "计算机学院", "13800000005", ""};
    private static final String[] TEACHING_HEADERS = {"学期", "课程", "教师", "行政班", "周次", "星期", "节次", "教室"};
    private static final String[] TEACHING_EXAMPLE = {"2026-2027-1", "数据库", "张三", "23级软件工程1班", "1-16", "周一", "1-2", "教A301"};

    // ================= 学生导入 =================

    public ImportResultVO importStudents(MultipartFile file) {
        List<Map<String, String>> rows = readExcel(file);
        ImportResultVO result = new ImportResultVO();
        result.setDefaultPassword(DEFAULT_PASSWORD);
        List<String> errors = new ArrayList<>();
        int success = 0;
        Set<String> seen = new HashSet<>();
        Long studentRoleId = requireRoleId("role_student");
        String operator = currentName();
        LocalDateTime now = LocalDateTime.now();
        for (int i = 0; i < rows.size(); i++) {
            int line = i + 2;
            Map<String, String> r = rows.get(i);
            String sid = val(r, "学号");
            String name = val(r, "姓名");
            String grade = val(r, "年级");
            String major = val(r, "专业");
            String cls = val(r, "班级");
            String college = val(r, "学院");
            String phone = val(r, "手机号");
            if (sid.isEmpty() && name.isEmpty() && cls.isEmpty()) {
                continue;
            }
            if (!sid.matches("^\\d{6,20}$")) {
                errors.add("第" + line + "行：学号「" + sid + "」必须是纯数字（学生编号）");
                continue;
            }
            if (name.isEmpty() || grade.isEmpty() || major.isEmpty() || cls.isEmpty()) {
                errors.add("第" + line + "行：学号/姓名/年级/专业/班级不能为空");
                continue;
            }
            if (college.isEmpty()) {
                college = "计算机学院";
            }
            if (!seen.add(sid)) {
                errors.add("第" + line + "行：学号 " + sid + " 在文件内重复");
                continue;
            }
            Long exists = authMapper.selectCount(new LambdaQueryWrapper<SysUserAuth>()
                    .eq(SysUserAuth::getIdentifier, sid).eq(SysUserAuth::getIdentityType, 1));
            if (exists != null && exists > 0) {
                errors.add("第" + line + "行：学号 " + sid + " 已存在");
                continue;
            }
            try {
                SysCohort cohort = findOrCreateCohort(cls, grade, major, college, operator, now);
                SysUser user = new SysUser();
                user.setName(name);
                user.setPhone(phone.isEmpty() ? null : phone);
                user.setStatus(0);
                user.setCohortId(cohort.getId());
                user.setCreator(operator);
                user.setCreateTime(now);
                user.setOperator(operator);
                user.setUpdateTime(now);
                user.setIsDeleted(0);
                user.setTenantCode(tenant());
                userMapper.insert(user);

                SysUserAuth auth = new SysUserAuth();
                auth.setUserId(user.getId());
                auth.setIdentityType(1);
                auth.setIdentifier(sid);
                auth.setCredential(passwordEncoder.encode(DEFAULT_PASSWORD));
                auth.setCreator(operator);
                auth.setCreateTime(now);
                auth.setOperator(operator);
                auth.setUpdateTime(now);
                auth.setIsDeleted(0);
                auth.setTenantCode(tenant());
                authMapper.insert(auth);

                SysUserRole ur = new SysUserRole();
                ur.setUserId(user.getId());
                ur.setRoleId(studentRoleId);
                ur.setCreator(operator);
                ur.setCreateTime(now);
                ur.setOperator(operator);
                ur.setUpdateTime(now);
                ur.setIsDeleted(0);
                ur.setTenantCode(tenant());
                userRoleMapper.insert(ur);
                success++;
            } catch (Exception e) {
                String m = e.getMessage() == null ? "" : e.getMessage();
                if (m.contains("idx_phone_tenant") || m.contains("Duplicate entry") && m.contains("phone")) {
                    m = "手机号已被其他账号使用";
                } else if (m.contains("Duplicate entry")) {
                    m = "数据重复";
                }
                errors.add("第" + line + "行：保存失败（" + m + "）");
            }
        }
        result.setTotal(success + errors.size());
        result.setSuccessCount(success);
        result.setFailCount(errors.size());
        result.setErrors(errors);
        return result;
    }

    // ================= 教师导入 =================

    public ImportResultVO importTeachers(MultipartFile file) {
        List<Map<String, String>> rows = readExcel(file);
        ImportResultVO result = new ImportResultVO();
        result.setDefaultPassword(DEFAULT_PASSWORD);
        List<String> errors = new ArrayList<>();
        int success = 0;
        Set<String> seen = new HashSet<>();
        Long teacherRoleId = requireRoleId("role_teacher");
        String operator = currentName();
        LocalDateTime now = LocalDateTime.now();
        for (int i = 0; i < rows.size(); i++) {
            int line = i + 2;
            Map<String, String> r = rows.get(i);
            String tid = val(r, "工号").toUpperCase();
            String name = val(r, "姓名");
            String college = val(r, "学院");
            String phone = val(r, "手机号");
            String pwd = val(r, "密码");
            if (tid.isEmpty() && name.isEmpty()) {
                continue;
            }
            if (!tid.matches("^[TL]\\d{4,}$")) {
                errors.add("第" + line + "行：工号「" + tid + "」需以 T 或 L 开头后接数字（如 T30101）");
                continue;
            }
            if (name.isEmpty() || college.isEmpty()) {
                errors.add("第" + line + "行：工号/姓名/学院不能为空");
                continue;
            }
            if (pwd.isEmpty()) {
                pwd = DEFAULT_PASSWORD;
            } else if (pwd.length() < 6 || pwd.length() > 32) {
                errors.add("第" + line + "行：密码长度需为 6-32 位");
                continue;
            }
            if (!seen.add(tid)) {
                errors.add("第" + line + "行：工号 " + tid + " 在文件内重复");
                continue;
            }
            Long exists = authMapper.selectCount(new LambdaQueryWrapper<SysUserAuth>()
                    .eq(SysUserAuth::getIdentifier, tid).eq(SysUserAuth::getIdentityType, 1));
            if (exists != null && exists > 0) {
                errors.add("第" + line + "行：工号 " + tid + " 已存在");
                continue;
            }
            try {
                SysUser user = new SysUser();
                user.setName(name);
                user.setPhone(phone.isEmpty() ? null : phone);
                user.setStatus(0);
                user.setCollege(college);
                user.setCreator(operator);
                user.setCreateTime(now);
                user.setOperator(operator);
                user.setUpdateTime(now);
                user.setIsDeleted(0);
                user.setTenantCode(tenant());
                userMapper.insert(user);

                SysUserAuth auth = new SysUserAuth();
                auth.setUserId(user.getId());
                auth.setIdentityType(1);
                auth.setIdentifier(tid);
                auth.setCredential(passwordEncoder.encode(pwd));
                auth.setCreator(operator);
                auth.setCreateTime(now);
                auth.setOperator(operator);
                auth.setUpdateTime(now);
                auth.setIsDeleted(0);
                auth.setTenantCode(tenant());
                authMapper.insert(auth);

                SysUserRole ur = new SysUserRole();
                ur.setUserId(user.getId());
                ur.setRoleId(teacherRoleId);
                ur.setCreator(operator);
                ur.setCreateTime(now);
                ur.setOperator(operator);
                ur.setUpdateTime(now);
                ur.setIsDeleted(0);
                ur.setTenantCode(tenant());
                userRoleMapper.insert(ur);
                success++;
            } catch (Exception e) {
                String m = e.getMessage() == null ? "" : e.getMessage();
                if (m.contains("idx_phone_tenant") || m.contains("Duplicate entry") && m.contains("phone")) {
                    m = "手机号已被其他账号使用";
                } else if (m.contains("Duplicate entry")) {
                    m = "数据重复";
                }
                errors.add("第" + line + "行：保存失败（" + m + "）");
            }
        }
        result.setTotal(success + errors.size());
        result.setSuccessCount(success);
        result.setFailCount(errors.size());
        result.setErrors(errors);
        return result;
    }

    // ================= 学生账号操作 =================

    public void resetStudentPassword(Long userId) {
        requireStudent(userId);
        authMapper.updatePassword(userId, passwordEncoder.encode(DEFAULT_PASSWORD));
    }

    public void setStudentStatus(Long userId, Integer status) {
        requireStudent(userId);
        SysUser u = new SysUser();
        u.setId(userId);
        u.setStatus(status != null && status != 0 ? 1 : 0);
        u.setUpdateTime(LocalDateTime.now());
        userMapper.updateById(u);
    }

    // ================= 模板 =================

    public byte[] template(String type, boolean example) {
        String[] headers;
        String[] exampleRow;
        switch (type) {
            case "teacher" -> { headers = TEACHER_HEADERS; exampleRow = TEACHER_EXAMPLE; }
            case "teaching" -> { headers = TEACHING_HEADERS; exampleRow = TEACHING_EXAMPLE; }
            default -> { headers = STUDENT_HEADERS; exampleRow = STUDENT_EXAMPLE; }
        }
        try (Workbook wb = new XSSFWorkbook(); ByteArrayOutputStream out = new ByteArrayOutputStream()) {
            Sheet sheet = wb.createSheet("模板");
            Row h = sheet.createRow(0);
            for (int i = 0; i < headers.length; i++) {
                h.createCell(i).setCellValue(headers[i]);
                sheet.setColumnWidth(i, 16 * 256);
            }
            if (example) {
                Row e = sheet.createRow(1);
                for (int i = 0; i < exampleRow.length; i++) {
                    e.createCell(i).setCellValue(exampleRow[i]);
                }
            }
            wb.write(out);
            return out.toByteArray();
        } catch (Exception e) {
            throw new IllegalStateException("生成模板失败", e);
        }
    }

    // ================= helpers =================

    public static List<Map<String, String>> readExcel(MultipartFile file) {
        if (file == null || file.isEmpty()) {
            throw BizException.badRequest("请选择要导入的 Excel 文件");
        }
        String fn = file.getOriginalFilename() == null ? "" : file.getOriginalFilename().toLowerCase();
        if (!fn.endsWith(".xlsx") && !fn.endsWith(".xls")) {
            throw BizException.badRequest("只支持 .xlsx 或 .xls 文件");
        }
        try (InputStream in = file.getInputStream(); Workbook wb = WorkbookFactory.create(in)) {
            Sheet sheet = wb.getSheetAt(0);
            DataFormatter fmt = new DataFormatter();
            Row headerRow = sheet.getRow(0);
            if (headerRow == null) {
                throw BizException.badRequest("Excel 第一行必须是表头");
            }
            Map<Integer, String> headers = new LinkedHashMap<>();
            for (Cell c : headerRow) {
                String hv = fmt.formatCellValue(c).trim();
                if (!hv.isEmpty()) {
                    headers.put(c.getColumnIndex(), hv);
                }
            }
            List<Map<String, String>> rows = new ArrayList<>();
            for (int ri = 1; ri <= sheet.getLastRowNum(); ri++) {
                Row row = sheet.getRow(ri);
                if (row == null) {
                    continue;
                }
                Map<String, String> m = new LinkedHashMap<>();
                boolean any = false;
                for (Map.Entry<Integer, String> e : headers.entrySet()) {
                    Cell c = row.getCell(e.getKey());
                    String v = c == null ? "" : fmt.formatCellValue(c).trim();
                    if (!v.isEmpty()) {
                        any = true;
                    }
                    m.put(e.getValue(), v);
                }
                if (any) {
                    rows.add(m);
                }
            }
            return rows;
        } catch (BizException e) {
            throw e;
        } catch (Exception e) {
            throw BizException.badRequest("Excel 解析失败：" + e.getMessage());
        }
    }

    private SysCohort findOrCreateCohort(String cls, String grade, String major, String college, String operator, LocalDateTime now) {
        SysCohort exist = cohortMapper.selectOne(new LambdaQueryWrapper<SysCohort>()
                .eq(SysCohort::getCohortName, cls)
                .eq(SysCohort::getGrade, grade)
                .eq(SysCohort::getMajor, major)
                .eq(SysCohort::getCollege, college)
                .last("limit 1"));
        if (exist != null) {
            return exist;
        }
        SysCohort c = new SysCohort();
        c.setCohortName(cls);
        c.setGrade(grade);
        c.setMajor(major);
        c.setCollege(college);
        c.setStatus(0);
        c.setRemark("Excel 导入自动创建");
        c.setCreator(operator);
        c.setCreateTime(now);
        c.setOperator(operator);
        c.setUpdateTime(now);
        c.setIsDeleted(0);
        c.setTenantCode(tenant());
        cohortMapper.insert(c);
        return c;
    }

    private void requireStudent(Long userId) {
        SysUser u = userId == null ? null : userMapper.selectById(userId);
        Long studentRole = roleMapper.selectOne(new LambdaQueryWrapper<SysRole>().eq(SysRole::getRoleCode, "role_student").last("limit 1")) == null
                ? null : roleMapper.selectOne(new LambdaQueryWrapper<SysRole>().eq(SysRole::getRoleCode, "role_student").last("limit 1")).getId();
        Long cnt = userRoleMapper.selectCount(new LambdaQueryWrapper<SysUserRole>()
                .eq(SysUserRole::getUserId, userId).eq(SysUserRole::getRoleId, studentRole));
        if (u == null || cnt == null || cnt == 0) {
            throw BizException.of("学生不存在");
        }
    }

    private Long requireRoleId(String roleCode) {
        SysRole role = roleMapper.selectOne(new LambdaQueryWrapper<SysRole>()
                .eq(SysRole::getRoleCode, roleCode).last("limit 1"));
        if (role == null) {
            throw new IllegalStateException("缺少角色 " + roleCode);
        }
        return role.getId();
    }

    private static String val(Map<String, String> r, String key) {
        String v = r.get(key);
        return v == null ? "" : v.trim();
    }

    private static String currentName() {
        var u = UserContext.get();
        return u == null || u.getUsername() == null ? "admin" : u.getUsername();
    }

    private static String tenant() {
        String t = UserContext.tenant();
        return t == null || t.isEmpty() ? "gitee" : t;
    }
}