package com.uav.auth.security;

import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import org.springframework.stereotype.Component;
import org.springframework.web.servlet.HandlerInterceptor;

import java.util.Map;

/** 令牌校验拦截器：拦截认证服务自身的受保护接口 */
@Component
public class AuthInterceptor implements HandlerInterceptor {

    public static final String ATTR_UID = "AUTH_UID";
    public static final String ATTR_USERNAME = "AUTH_USERNAME";
    public static final String ATTR_ROLE = "AUTH_ROLE";

    private final JwtUtil jwt;

    public AuthInterceptor(JwtUtil jwt) {
        this.jwt = jwt;
    }

    @Override
    public boolean preHandle(HttpServletRequest req, HttpServletResponse resp, Object handler) throws Exception {
        Map<String, Object> payload = jwt.parse(bearer(req.getHeader("Authorization")));
        if (payload == null) {
            resp.setStatus(HttpServletResponse.SC_UNAUTHORIZED);
            resp.setCharacterEncoding("UTF-8");
            resp.setContentType("text/plain;charset=UTF-8");
            resp.getWriter().write("未登录或登录已过期，请重新登录");
            return false;
        }
        req.setAttribute(ATTR_UID, payload.get("uid"));
        req.setAttribute(ATTR_USERNAME, payload.get("sub"));
        req.setAttribute(ATTR_ROLE, payload.get("role"));
        return true;
    }

    /** 兼容 "Bearer xxx" 与裸 token 两种写法 */
    public static String bearer(String header) {
        if (header == null) {
            return null;
        }
        String h = header.trim();
        if (h.regionMatches(true, 0, "Bearer ", 0, 7)) {
            return h.substring(7).trim();
        }
        return h;
    }
}
