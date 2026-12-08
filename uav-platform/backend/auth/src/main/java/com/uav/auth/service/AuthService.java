package com.uav.auth.service;

import com.uav.auth.bean.SysUser;
import com.uav.auth.dao.UserRepository;
import com.uav.auth.security.JwtUtil;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDateTime;
import java.time.format.DateTimeFormatter;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.stream.Collectors;

@Service
public class AuthService {

    private static final DateTimeFormatter FMT = DateTimeFormatter.ofPattern("yyyy-MM-dd HH:mm:ss");
    private static final String ROLE_ADMIN = "ADMIN";        // 系统管理员
    private static final String ROLE_FLEET = "FLEET";        // 机队管理员
    private static final String ROLE_ENGINEER = "ENGINEER";  // 维修工程师
    private static final String ROLE_OPERATOR = "OPERATOR";  // 无人机操作员
    private static final String ROLE_BATTERY = "BATTERY";    // 电池与备件管理员
    /** 旧数据里的 USER 保留为兼容值，语义等同 OPERATOR */
    private static final String ROLE_USER = "USER";
    private static final java.util.Set<String> ROLES = java.util.Set.of(
            ROLE_ADMIN, ROLE_FLEET, ROLE_ENGINEER, ROLE_OPERATOR, ROLE_BATTERY, ROLE_USER);
    private static final String ENABLED = "启用";
    private static final String DISABLED = "停用";

    private final UserRepository repo;
    private final JwtUtil jwt;
    private final BCryptPasswordEncoder encoder = new BCryptPasswordEncoder();

    public AuthService(UserRepository repo, JwtUtil jwt) {
        this.repo = repo;
        this.jwt = jwt;
    }


    public record UserView(Long id, String username, String realName, String role, String status,
                           String phone, String email, String createdAt, String lastLoginAt) {
    }

    public record LoginResult(String token, long expiresIn, String tokenType, UserView user) {
    }


    @Transactional
    public LoginResult register(String username, String password, String realName, String phone, String email) {
        String u = requireUsername(username);
        requirePassword(password);
        if (repo.existsByUsername(u)) {
            throw new IllegalArgumentException("账号「" + u + "」已被注册，请换一个");
        }
        SysUser user = new SysUser();
        user.setUsername(u);
        user.setPassword(encoder.encode(password));
        user.setRealName(realName == null || realName.isBlank() ? u : realName.trim());
        // 注册一律为普通机务人员
        user.setRole(ROLE_OPERATOR);
        user.setStatus(ENABLED);
        user.setPhone(trim(phone));
        user.setEmail(trim(email));
        user.setCreatedAt(LocalDateTime.now());
        return issue(repo.save(user));
    }

    @Transactional
    public LoginResult login(String username, String password) {
        String u = requireUsername(username);
        if (password == null || password.isEmpty()) {
            throw new IllegalArgumentException("请输入密码");
        }
        SysUser user = repo.findByUsername(u)
                .orElseThrow(() -> new IllegalArgumentException("账号或密码错误"));
        if (!encoder.matches(password, user.getPassword())) {
            throw new IllegalArgumentException("账号或密码错误");
        }
        if (!ENABLED.equals(user.getStatus())) {
            throw new IllegalArgumentException("该账号已被停用，请联系管理员");
        }
        user.setLastLoginAt(LocalDateTime.now());
        repo.save(user);
        return issue(user);
    }

    private LoginResult issue(SysUser user) {
        String token = jwt.create(user.getId(), user.getUsername(), user.getRealName(), user.getRole());
        return new LoginResult(token, jwt.getTtlSeconds(), "Bearer", view(user));
    }


    public UserView me(String username) {
        return view(findByUsername(username));
    }

    @Transactional
    public void changePassword(String username, String oldPassword, String newPassword) {
        SysUser user = findByUsername(username);
        if (oldPassword == null || !encoder.matches(oldPassword, user.getPassword())) {
            throw new IllegalArgumentException("原密码不正确");
        }
        requirePassword(newPassword);
        if (oldPassword.equals(newPassword)) {
            throw new IllegalArgumentException("新密码不能与原密码相同");
        }
        user.setPassword(encoder.encode(newPassword));
        repo.save(user);
    }

    @Transactional
    public UserView updateProfile(String username, String realName, String phone, String email) {
        SysUser user = findByUsername(username);
        if (realName != null && !realName.isBlank()) {
            user.setRealName(realName.trim());
        }
        user.setPhone(trim(phone));
        user.setEmail(trim(email));
        return view(repo.save(user));
    }


    public List<UserView> listUsers(String keyword) {
        String kw = keyword == null ? "" : keyword.trim().toLowerCase();
        return repo.findAllByOrderByIdAsc().stream()
                .filter(u -> kw.isEmpty()
                        || u.getUsername().toLowerCase().contains(kw)
                        || (u.getRealName() != null && u.getRealName().toLowerCase().contains(kw)))
                .map(this::view)
                .collect(Collectors.toList());
    }

    @Transactional
    public UserView setStatus(Long id, String status) {
        if (!ENABLED.equals(status) && !DISABLED.equals(status)) {
            throw new IllegalArgumentException("状态只能是「启用」或「停用」");
        }
        SysUser user = findById(id);
        if (DISABLED.equals(status)) {
            ensureNotLastEnabledAdmin(user, "停用");
        }
        user.setStatus(status);
        return view(repo.save(user));
    }

    @Transactional
    public UserView setRole(Long id, String role) {
        if (role == null || !ROLES.contains(role)) {
            throw new IllegalArgumentException("角色只能是 " + ROLES + " 之一");
        }
        SysUser user = findById(id);
        if (!ROLE_ADMIN.equals(role)) {
            ensureNotLastEnabledAdmin(user, "降级");
        }
        user.setRole(role);
        return view(repo.save(user));
    }

    @Transactional
    public void delete(Long id, String operator) {
        SysUser user = findById(id);
        if (user.getUsername().equals(operator)) {
            throw new IllegalArgumentException("不能删除当前登录的账号");
        }
        ensureNotLastEnabledAdmin(user, "删除");
        repo.delete(user);
    }

    public Map<String, Object> stats() {
        List<SysUser> all = repo.findAll();
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("total", all.size());
        m.put("admin", all.stream().filter(u -> ROLE_ADMIN.equals(u.getRole())).count());
        m.put("fleet", all.stream().filter(u -> ROLE_FLEET.equals(u.getRole())).count());
        m.put("engineer", all.stream().filter(u -> ROLE_ENGINEER.equals(u.getRole())).count());
        m.put("operator", all.stream().filter(u -> ROLE_OPERATOR.equals(u.getRole())).count());
        m.put("battery", all.stream().filter(u -> ROLE_BATTERY.equals(u.getRole())).count());
        m.put("user", all.stream().filter(u -> !ROLE_ADMIN.equals(u.getRole())).count());
        m.put("enabled", all.stream().filter(u -> ENABLED.equals(u.getStatus())).count());
        m.put("disabled", all.stream().filter(u -> DISABLED.equals(u.getStatus())).count());
        return m;
    }


    private UserView view(SysUser u) {
        return new UserView(u.getId(), u.getUsername(), u.getRealName(), u.getRole(), u.getStatus(),
                u.getPhone(), u.getEmail(),
                u.getCreatedAt() == null ? null : u.getCreatedAt().format(FMT),
                u.getLastLoginAt() == null ? null : u.getLastLoginAt().format(FMT));
    }

    private SysUser findByUsername(String username) {
        return repo.findByUsername(username)
                .orElseThrow(() -> new IllegalArgumentException("账号不存在"));
    }

    private SysUser findById(Long id) {
        return repo.findById(id)
                .orElseThrow(() -> new IllegalArgumentException("用户不存在"));
    }

    private void ensureNotLastEnabledAdmin(SysUser target, String action) {
        if (!ROLE_ADMIN.equals(target.getRole()) || !ENABLED.equals(target.getStatus())) {
            return;
        }
        long enabledAdmins = repo.findAll().stream()
                .filter(u -> ROLE_ADMIN.equals(u.getRole()) && ENABLED.equals(u.getStatus()))
                .count();
        if (enabledAdmins <= 1) {
            throw new IllegalArgumentException("系统至少需保留一个启用的管理员，无法" + action);
        }
    }

    private String requireUsername(String username) {
        String u = trim(username);
        if (u == null || u.isEmpty()) {
            throw new IllegalArgumentException("请输入账号");
        }
        if (!u.matches("^[A-Za-z0-9_]{3,20}$")) {
            throw new IllegalArgumentException("账号需为 3~20 位字母、数字或下划线");
        }
        return u;
    }

    private void requirePassword(String password) {
        if (password == null || password.length() < 6) {
            throw new IllegalArgumentException("密码长度至少 6 位");
        }
        if (password.length() > 64) {
            throw new IllegalArgumentException("密码过长");
        }
    }

    private String trim(String s) {
        return s == null ? null : s.trim();
    }
}
