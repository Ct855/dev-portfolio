package com.uav.auth.controller;

import com.uav.auth.security.AuthInterceptor;
import com.uav.auth.security.JwtUtil;
import com.uav.auth.service.AuthService;
import jakarta.servlet.http.HttpServletRequest;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.Map;

@RestController
@RequestMapping("/api")
public class AuthController {

    /** 业务异常 → 403（放在类内，避免与其他服务的 400 处理冲突） */
    public static class Forbidden extends RuntimeException {
        public Forbidden(String message) {
            super(message);
        }
    }

    public record RegisterReq(String username, String password, String realName, String phone, String email) {
    }

    public record LoginReq(String username, String password) {
    }

    public record PasswordReq(String oldPassword, String newPassword) {
    }

    public record ProfileReq(String realName, String phone, String email) {
    }

    private final AuthService service;
    private final JwtUtil jwt;

    public AuthController(AuthService service, JwtUtil jwt) {
        this.service = service;
        this.jwt = jwt;
    }


    @PostMapping("/register")
    public AuthService.LoginResult register(@RequestBody RegisterReq req) {
        return service.register(req.username(), req.password(), req.realName(), req.phone(), req.email());
    }

    @PostMapping("/login")
    public AuthService.LoginResult login(@RequestBody LoginReq req) {
        return service.login(req.username(), req.password());
    }

    /** 网关鉴活端点（nginx auth_request 子请求调用，不对外暴露） */
    @GetMapping("/verify")
    public ResponseEntity<Void> verify(@RequestHeader(value = "Authorization", required = false) String authorization) {
        Map<String, Object> payload = jwt.parse(AuthInterceptor.bearer(authorization));
        if (payload == null) {
            return ResponseEntity.status(HttpStatus.UNAUTHORIZED).build();
        }
        return ResponseEntity.ok()
                .header("X-Auth-User", String.valueOf(payload.get("sub")))
                .header("X-Auth-Role", String.valueOf(payload.get("role")))
                .build();
    }


    @GetMapping("/me")
    public AuthService.UserView me(HttpServletRequest req) {
        return service.me(username(req));
    }

    @PostMapping("/password")
    public Map<String, Object> changePassword(@RequestBody PasswordReq req, HttpServletRequest request) {
        service.changePassword(username(request), req.oldPassword(), req.newPassword());
        return Map.of("ok", true, "message", "密码已修改，请使用新密码重新登录");
    }

    @PutMapping("/profile")
    public AuthService.UserView updateProfile(@RequestBody ProfileReq req, HttpServletRequest request) {
        return service.updateProfile(username(request), req.realName(), req.phone(), req.email());
    }


    @GetMapping("/users")
    public List<AuthService.UserView> users(@RequestParam(defaultValue = "") String keyword,
                                            HttpServletRequest req) {
        requireAdmin(req);
        return service.listUsers(keyword);
    }

    @GetMapping("/stats")
    public Map<String, Object> stats(HttpServletRequest req) {
        requireAdmin(req);
        return service.stats();
    }

    @PutMapping("/users/{id}/status")
    public AuthService.UserView setStatus(@PathVariable Long id, @RequestParam String status,
                                          HttpServletRequest req) {
        requireAdmin(req);
        if (id.equals(currentUid(req))) {
            throw new Forbidden("不能修改当前登录账号的状态");
        }
        return service.setStatus(id, status);
    }

    @PutMapping("/users/{id}/role")
    public AuthService.UserView setRole(@PathVariable Long id, @RequestParam String role,
                                        HttpServletRequest req) {
        requireAdmin(req);
        if (id.equals(currentUid(req))) {
            throw new Forbidden("不能修改当前登录账号的角色");
        }
        return service.setRole(id, role);
    }

    @DeleteMapping("/users/{id}")
    public Map<String, Object> delete(@PathVariable Long id, HttpServletRequest req) {
        requireAdmin(req);
        service.delete(id, username(req));
        return Map.of("ok", true, "message", "用户已删除");
    }


    private String username(HttpServletRequest req) {
        Object v = req.getAttribute(AuthInterceptor.ATTR_USERNAME);
        if (v == null) {
            throw new Forbidden("未登录");
        }
        return String.valueOf(v);
    }

    private Long currentUid(HttpServletRequest req) {
        Object v = req.getAttribute(AuthInterceptor.ATTR_UID);
        return v instanceof Number ? ((Number) v).longValue() : null;
    }

    private void requireAdmin(HttpServletRequest req) {
        if (!"ADMIN".equals(String.valueOf(req.getAttribute(AuthInterceptor.ATTR_ROLE)))) {
            throw new Forbidden("需要管理员权限");
        }
    }


    @ExceptionHandler(IllegalArgumentException.class)
    public ResponseEntity<String> badRequest(IllegalArgumentException e) {
        return ResponseEntity.badRequest().body(e.getMessage());
    }

    @ExceptionHandler(Forbidden.class)
    public ResponseEntity<String> forbidden(Forbidden e) {
        return ResponseEntity.status(HttpStatus.FORBIDDEN).body(e.getMessage());
    }
}
