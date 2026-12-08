package com.uav.battery.controller;

import com.uav.battery.bean.Battery;
import com.uav.battery.bean.ChargeCycle;
import com.uav.battery.service.BatteryService;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.List;

@RestController
@RequestMapping("/api")
public class BatteryController {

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

    private final BatteryService service;

    public BatteryController(BatteryService service) {
        this.service = service;
    }

    /** 供成本统计服务远程调用 */
    @GetMapping("/batteries")
    public List<Battery> list() {
        return service.list();
    }

    @PostMapping("/batteries")
    public Battery add(@RequestBody Battery b,
                       @RequestHeader(value = "X-Auth-Role", required = false) String role) {
        requireRole(role, "BATTERY", "ADMIN");
        return service.add(b);
    }

    /** 登记充放电记录 */
    @PostMapping("/batteries/{batteryNo}/cycles")
    public Battery addCycle(@PathVariable String batteryNo, @RequestBody ChargeCycle c,
                            @RequestHeader(value = "X-Auth-Role", required = false) String role) {
        requireRole(role, "BATTERY", "ENGINEER", "ADMIN");
        return service.addCycle(batteryNo, c);
    }

    /** 评估电池健康度（SOH 分级 + 阈值停用） */
    @PostMapping("/batteries/{batteryNo}/assess")
    public Battery assess(@PathVariable String batteryNo,
                          @RequestHeader(value = "X-Auth-Role", required = false) String role) {
        requireRole(role, "BATTERY", "ADMIN");
        return service.assess(batteryNo);
    }


    /** 在库 → 在用（装配备用） */
    /** 回滚迁移：建议停用 → 在用（管理员授权） */
    @PostMapping("/batteries/{batteryNo}/reactivate")
    public Battery reactivate(@PathVariable String batteryNo,
                              @RequestParam(defaultValue = "") String reason,
                              @RequestHeader(value = "X-Auth-Role", required = false) String role) {
        requireRole(role, "ADMIN");
        return service.reactivate(batteryNo, reason);
    }

    @PostMapping("/batteries/{batteryNo}/install")
    public Battery install(@PathVariable String batteryNo,
                           @RequestParam String droneCode,
                            @org.springframework.web.bind.annotation.RequestHeader(value = "X-Auth-Role", required = false) String role) {
        requireRole(role, "BATTERY", "ADMIN");
        return service.install(batteryNo, droneCode);
    }

    /** 在用 → 在库（拆下归还） */
    @PostMapping("/batteries/{batteryNo}/remove")
    public Battery remove(@PathVariable String batteryNo,
                            @org.springframework.web.bind.annotation.RequestHeader(value = "X-Auth-Role", required = false) String role) {
        requireRole(role, "BATTERY", "ADMIN");
        return service.remove(batteryNo);
    }

    /** 提交报废：在库/在用/建议停用 → 报废审批中 */
    @PostMapping("/batteries/{batteryNo}/scrap")
    public Battery submitScrap(@PathVariable String batteryNo,
                               @RequestParam(defaultValue = "") String reason,
                            @org.springframework.web.bind.annotation.RequestHeader(value = "X-Auth-Role", required = false) String role) {
        requireRole(role, "BATTERY", "ADMIN");
        return service.submitScrap(batteryNo, reason);
    }

    /** 报废审批：通过 → 已报废 */
    @PostMapping("/batteries/{batteryNo}/scrap/approve")
    public Battery approveScrap(@PathVariable String batteryNo,
                                @RequestParam(defaultValue = "true") boolean approved,
                                @RequestParam(defaultValue = "") String approver,
                                @RequestHeader(value = "X-Auth-Role", required = false) String role) {
        requireRole(role, "BATTERY", "ADMIN");
        return service.approveScrap(batteryNo, approved, approver);
    }

    /** 更换电池：生成「更换电池」维修工单（跨服务调用维保计划服务） */
    @PostMapping("/batteries/{batteryNo}/replace")
    public Battery replaceBattery(@PathVariable String batteryNo,
                                  @RequestParam(defaultValue = "") String reason,
                                  @RequestHeader(value = "X-Auth-Role", required = false) String role) {
        requireRole(role, "BATTERY", "ENGINEER", "ADMIN");
        return service.replaceBattery(batteryNo, reason);
    }

    @GetMapping("/batteries/summary")
    public java.util.Map<String, Long> summary() {
        return service.statusSummary();
    }

    @ExceptionHandler(IllegalArgumentException.class)
    public ResponseEntity<String> badRequest(IllegalArgumentException e) {
        return ResponseEntity.badRequest().body(e.getMessage());
    }
}
