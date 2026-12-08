package com.uav.archive.controller;

import com.uav.archive.bean.Drone;
import com.uav.archive.bean.InspectionRecord;
import com.uav.archive.bean.Policy;
import com.uav.archive.service.ArchiveService;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.math.BigDecimal;
import java.util.List;
import java.util.Map;

@RestController
@RequestMapping("/api")
public class ArchiveController {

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

    private final ArchiveService service;
    private final com.uav.archive.config.ArchiveScheduler scheduler;

    public ArchiveController(ArchiveService service,
                             com.uav.archive.config.ArchiveScheduler scheduler) {
        this.service = service;
        this.scheduler = scheduler;
    }


    @GetMapping("/drones")
    public List<Drone> drones(@RequestParam(defaultValue = "") String keyword,
                              @RequestParam(defaultValue = "") String status) {
        return service.listDrones(keyword, status);
    }

    @GetMapping("/drones/{code}")
    public Drone drone(@PathVariable String code) {
        return service.getDrone(code);
    }

    /** 档案分页查询 */
    @GetMapping("/drones/page")
    public Map<String, Object> pageDrones(@RequestParam(defaultValue = "") String keyword,
                                         @RequestParam(defaultValue = "") String status,
                                         @RequestParam(defaultValue = "0") int page,
                                         @RequestParam(defaultValue = "20") int size) {
        return service.pageDrones(keyword, status, page, size);
    }

    @PostMapping("/drones")
    public Drone addDrone(@RequestBody Drone d,
                            @org.springframework.web.bind.annotation.RequestHeader(value = "X-Auth-Role", required = false) String role) {
        requireRole(role, "FLEET", "ADMIN");
        return service.addDrone(d);
    }

    /** 变更设备状态（状态机校验 + 跨服务校验未闭环工单） */
    @PostMapping("/drones/{code}/status")
    public Drone changeStatus(@PathVariable String code, @RequestParam String status,
                             @RequestHeader(value = "X-Auth-Role", required = false) String role) {
        requireRole(role, "FLEET", "ADMIN");
        return service.changeStatus(code, status);
    }

    /** 回滚：撤销累计飞行时长/架次 */
    @PostMapping("/drones/{code}/rollback-accumulation")
    public Drone rollbackAccumulation(@PathVariable String code,
                                      @RequestParam double hours,
                                      @RequestParam int sorties) {
        return service.rollbackAccumulation(code, hours, sorties);
    }

    /** 电池信息回写（电池服务调用：装机电池编号 + SOH） */
    @PostMapping("/drones/{code}/battery")
    public Drone updateBattery(@PathVariable String code,
                               @RequestParam(defaultValue = "") String batteryNo,
                               @RequestParam(required = false) Double soh) {
        return service.updateBattery(code, batteryNo, soh);
    }

    /** 部件待补录清单 */
    @GetMapping("/drones/pending-parts")
    public List<Drone> pendingParts() {
        return service.pendingParts();
    }

    /** 四类部件登记（机架/动力/飞控/载荷） */
    @PostMapping("/drones/{code}/parts")
    public Drone registerParts(@PathVariable String code,
                               @RequestBody java.util.Map<String, String> parts,
                            @org.springframework.web.bind.annotation.RequestHeader(value = "X-Auth-Role", required = false) String role) {
        requireRole(role, "FLEET", "ADMIN");
        return service.registerParts(code, parts);
    }

    /** 提交建档：建档中 → 在用 */
    @PostMapping("/drones/{code}/activate")
    public Drone activate(@PathVariable String code,
                            @org.springframework.web.bind.annotation.RequestHeader(value = "X-Auth-Role", required = false) String role) {
        requireRole(role, "FLEET", "ADMIN");
        return service.activate(code);
    }

    @PostMapping("/drones/{code}/accumulation")
    public Drone accumulation(@PathVariable String code,
                              @RequestParam double hours, @RequestParam int sorties) {
        return service.updateAccumulation(code, hours, sorties);
    }

    @PostMapping("/drones/{code}/repair")
    public Drone repair(@PathVariable String code) {
        return service.addRepair(code);
    }




    @PostMapping("/policies")
    public Policy addPolicy(@RequestBody Policy p,
                            @org.springframework.web.bind.annotation.RequestHeader(value = "X-Auth-Role", required = false) String role) {
        requireRole(role, "FLEET", "ADMIN");
        return service.addPolicy(p);
    }

    @GetMapping("/policies")
    public List<Policy> policies() {
        return service.listPolicies();
    }

    /** 手动触发每日到期判定（页面/测试用，等价于 02:30 定时任务） */
    /** 保险/年检费用条目（供成本服务归集） */
    @GetMapping("/cost-items")
    public java.util.List<java.util.Map<String, Object>> costItems(@RequestParam String from,
                                                                  @RequestParam String to) {
        return service.costItems(from, to);
    }

    @PostMapping("/policies/expiry-check")
    public String expiryCheck(
                            @org.springframework.web.bind.annotation.RequestHeader(value = "X-Auth-Role", required = false) String role) {
        requireRole(role, "FLEET", "ADMIN");
        scheduler.dailyExpiryCheck();
        return "ok";
    }


    @PostMapping("/policies/{policyNo}/activate")
    public Policy activatePolicy(@PathVariable String policyNo,
                            @org.springframework.web.bind.annotation.RequestHeader(value = "X-Auth-Role", required = false) String role) {
        requireRole(role, "FLEET", "ADMIN");
        return service.activatePolicy(policyNo);
    }

    @PostMapping("/policies/{policyNo}/renew")
    public Policy renewPolicy(@PathVariable String policyNo,
                            @org.springframework.web.bind.annotation.RequestHeader(value = "X-Auth-Role", required = false) String role) {
        requireRole(role, "FLEET", "ADMIN");
        return service.renewPolicy(policyNo);
    }

    @PostMapping("/policies/{policyNo}/renew/done")
    public Policy renewDone(@PathVariable String policyNo,
                            @RequestParam(defaultValue = "0") BigDecimal premium,
                            @org.springframework.web.bind.annotation.RequestHeader(value = "X-Auth-Role", required = false) String role) {
        requireRole(role, "FLEET", "ADMIN");
        return service.renewDone(policyNo, premium);
    }

    @PostMapping("/policies/{policyNo}/expire")
    public Policy expirePolicy(@PathVariable String policyNo,
                            @org.springframework.web.bind.annotation.RequestHeader(value = "X-Auth-Role", required = false) String role) {
        requireRole(role, "FLEET", "ADMIN");
        return service.expirePolicy(policyNo);
    }
    @PostMapping("/inspections")
    public InspectionRecord addInspection(@RequestBody InspectionRecord r,
                            @org.springframework.web.bind.annotation.RequestHeader(value = "X-Auth-Role", required = false) String role) {
        requireRole(role, "FLEET", "ADMIN");
        return service.addInspection(r);
    }

    @GetMapping("/inspections")
    public List<InspectionRecord> inspections() {
        return service.listInspections();
    }


    @GetMapping("/indicators")
    public Map<String, Object> indicators(@RequestParam String from, @RequestParam String to) {
        return service.indicators(from, to);
    }


    @ExceptionHandler(IllegalArgumentException.class)
    public ResponseEntity<String> badRequest(IllegalArgumentException e) {
        return ResponseEntity.badRequest().body(e.getMessage());
    }
}
