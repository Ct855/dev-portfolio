package com.uav.flight.controller;

import com.uav.flight.bean.FlightRecord;
import com.uav.flight.service.FlightService;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.Map;

@RestController
@RequestMapping("/api")
public class FlightController {

    /** 角色校验：网关注入 X-Auth-Role */
    private static void requireRole(String role, String... allowed) {
        if (role == null || role.isBlank()) return;
        for (String a : allowed) {
            if (a.equals(role)) return;
        }
        throw new org.springframework.web.server.ResponseStatusException(
                org.springframework.http.HttpStatus.FORBIDDEN,
                "当前角色「" + role + "」无权执行该操作，需要：" + String.join("/", allowed));
    }

    private final FlightService service;

    public FlightController(FlightService service) {
        this.service = service;
    }

    @GetMapping("/records")
    public List<FlightRecord> records(@RequestParam(defaultValue = "") String status) {
        return service.list(status);
    }

    @PostMapping("/records")
    public FlightRecord submit(@RequestBody FlightRecord r,
                           @RequestHeader(value = "X-Auth-Role", required = false) String role) {
        requireRole(role, "OPERATOR", "ENGINEER", "ADMIN");
        return service.submit(r);
    }

    /** 审核飞行记录 */
    @PostMapping("/records/{id}/audit")
    public Map<String, Object> audit(@PathVariable Long id,
                                     @RequestParam(defaultValue = "true") boolean approved,
                                     @RequestHeader(value = "X-Auth-Role", required = false) String role) {
        requireRole(role, "ENGINEER", "FLEET", "ADMIN");
        return service.audit(id, approved);
    }


    /** 导入飞控日志（文本） */
    @PostMapping(value = "/records/import", consumes = "text/plain")
    public Map<String, Object> importLog(@RequestBody String text,
                                        @RequestHeader(value = "X-Auth-Role", required = false) String role) {
        requireRole(role, "OPERATOR", "ENGINEER", "ADMIN");
        return service.importLog(text);
    }

    /** 补录/修正后重新提交：待补录、已驳回 -> 待审核 */
    /** 回滚：已累计 -> 待审核 */
    @PostMapping("/records/{id}/rollback")
    public Map<String, Object> rollback(@PathVariable Long id,
                                        @RequestParam(defaultValue = "") String reason,
                            @org.springframework.web.bind.annotation.RequestHeader(value = "X-Auth-Role", required = false) String role) {
        requireRole(role, "OPERATOR", "ENGINEER", "ADMIN");
        return service.rollback(id, reason);
    }

    @PostMapping("/records/{id}/resubmit")
    public FlightRecord resubmit(@PathVariable Long id, @RequestBody FlightRecord patch,
                            @org.springframework.web.bind.annotation.RequestHeader(value = "X-Auth-Role", required = false) String role) {
        requireRole(role, "OPERATOR", "ENGINEER", "ADMIN");
        return service.resubmit(id, patch);
    }

    @ExceptionHandler(IllegalArgumentException.class)
    public ResponseEntity<String> badRequest(IllegalArgumentException e) {
        return ResponseEntity.badRequest().body(e.getMessage());
    }
}
