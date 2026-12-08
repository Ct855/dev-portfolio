package com.uav.auth.security;

import com.fasterxml.jackson.databind.ObjectMapper;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.time.Instant;
import java.util.Base64;
import java.util.LinkedHashMap;
import java.util.Map;

/** 轻量 JWT（HS256）实现：不依赖第三方 JWT 库 */
@Component
public class JwtUtil {

    private static final String HMAC = "HmacSHA256";
    private static final Base64.Encoder B64E = Base64.getUrlEncoder().withoutPadding();
    private static final Base64.Decoder B64D = Base64.getUrlDecoder();
    private static final ObjectMapper JSON = new ObjectMapper();

    private final byte[] secret;
    private final long ttlSeconds;

    public JwtUtil(@Value("${jwt.secret}") String secret,
                   @Value("${jwt.ttl-minutes:480}") long ttlMinutes) {
        this.secret = secret.getBytes(StandardCharsets.UTF_8);
        this.ttlSeconds = ttlMinutes * 60L;
    }

    public long getTtlSeconds() {
        return ttlSeconds;
    }

    public String create(Long uid, String username, String realName, String role) {
        Map<String, Object> header = new LinkedHashMap<>();
        header.put("alg", "HS256");
        header.put("typ", "JWT");

        long now = Instant.now().getEpochSecond();
        Map<String, Object> payload = new LinkedHashMap<>();
        payload.put("uid", uid);
        payload.put("sub", username);
        payload.put("name", realName == null ? "" : realName);
        payload.put("role", role);
        payload.put("iat", now);
        payload.put("exp", now + ttlSeconds);

        String body = B64E.encodeToString(write(header)) + "." + B64E.encodeToString(write(payload));
        return body + "." + B64E.encodeToString(sign(body));
    }

    /** 校验签名与有效期 */
    public Map<String, Object> parse(String token) {
        if (token == null || token.isBlank()) {
            return null;
        }
        String[] parts = token.split("\\.");
        if (parts.length != 3) {
            return null;
        }
        try {
            String body = parts[0] + "." + parts[1];
            byte[] expected = sign(body);
            byte[] actual = B64D.decode(parts[2]);
            // 常量时间比较，避免时序侧信道
            if (!MessageDigest.isEqual(expected, actual)) {
                return null;
            }
            @SuppressWarnings("unchecked")
            Map<String, Object> payload = JSON.readValue(B64D.decode(parts[1]), Map.class);
            Object exp = payload.get("exp");
            if (!(exp instanceof Number) || ((Number) exp).longValue() < Instant.now().getEpochSecond()) {
                return null;
            }
            return payload;
        } catch (RuntimeException | java.io.IOException e) {
            return null;
        }
    }

    public static String usernameOf(Map<String, Object> payload) {
        return payload == null ? null : String.valueOf(payload.get("sub"));
    }

    public static String roleOf(Map<String, Object> payload) {
        return payload == null ? null : String.valueOf(payload.get("role"));
    }

    private byte[] sign(String body) {
        try {
            Mac mac = Mac.getInstance(HMAC);
            mac.init(new SecretKeySpec(secret, HMAC));
            return mac.doFinal(body.getBytes(StandardCharsets.UTF_8));
        } catch (Exception e) {
            throw new IllegalStateException("JWT 签名失败", e);
        }
    }

    private byte[] write(Object o) {
        try {
            return JSON.writeValueAsBytes(o);
        } catch (Exception e) {
            throw new IllegalStateException("JWT 序列化失败", e);
        }
    }
}
