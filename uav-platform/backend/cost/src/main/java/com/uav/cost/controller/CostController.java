package com.uav.cost.controller;

import com.uav.cost.bean.CostRecord;
import com.uav.cost.bean.FleetAssessment;
import com.uav.cost.service.CostService;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.nio.charset.StandardCharsets;
import java.util.List;
import java.util.Map;

@RestController
@RequestMapping("/api")
public class CostController {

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

    private final CostService service;

    public CostController(CostService service) {
        this.service = service;
    }


    @GetMapping("/costs")
    public List<CostRecord> costs(@RequestParam(defaultValue = "") String from,
                                  @RequestParam(defaultValue = "") String to,
                                  @RequestParam(defaultValue = "") String droneCode) {
        return service.listCosts(from, to, droneCode);
    }
    /** 费用台账 */
    @PostMapping("/costs")
    public CostRecord add(@RequestBody CostRecord c) {
        return service.addCost(c);
    }

    /** 费用归集 */
    @PostMapping("/costs/aggregate")
    public Map<String, Object> aggregate(@RequestParam String from, @RequestParam String to,
                                        @RequestHeader(value = "X-Auth-Role", required = false) String role) {
        requireRole(role, "FLEET", "ADMIN");
        return service.aggregate(from, to);
    }

    /** 导出成本台账 */
    @GetMapping(value = "/export", produces = "text/csv")
    public ResponseEntity<String> export() {
        String csv = service.csv();
        return ResponseEntity.ok()
                .header(HttpHeaders.CONTENT_DISPOSITION, "attachment; filename=cost-ledger.csv")
                .contentType(new MediaType("text", "csv", StandardCharsets.UTF_8))
                .body(csv);
    }

    /** 机队健康度评估 */
    @PostMapping("/assessments/fleet")
    public FleetAssessment fleet(@RequestParam String from, @RequestParam String to,
                                @RequestHeader(value = "X-Auth-Role", required = false) String role) {
        requireRole(role, "FLEET", "ADMIN");
        return service.fleetAssess(from, to);
    }
    /** 健康度评估记录列表 */
    @GetMapping("/assessments")
    public List<FleetAssessment> assessments() {
        return service.listAssessments();
    }

    /** 趋势分析：近 N 个月按月汇总 */
    @GetMapping("/costs/trend")
    public java.util.List<java.util.Map<String, Object>> trend(@RequestParam(defaultValue = "6") int months) {
        return service.trend(months);
    }


    @PostMapping("/costs/{id}/adjust")
    public com.uav.cost.bean.CostRecord adjust(@PathVariable Long id,
                                               @RequestParam(defaultValue = "") String note,
                            @org.springframework.web.bind.annotation.RequestHeader(value = "X-Auth-Role", required = false) String role) {
        requireRole(role, "FLEET", "ADMIN");
        return service.adjust(id, note);
    }

    @PostMapping("/costs/{id}/adjust/confirm")
    public com.uav.cost.bean.CostRecord confirmAdjust(@PathVariable Long id,
                            @org.springframework.web.bind.annotation.RequestHeader(value = "X-Auth-Role", required = false) String role) {
        requireRole(role, "FLEET", "ADMIN");
        return service.confirmAdjust(id);
    }

    /** 回滚迁移：已调整 → 已归集 */
    @PostMapping("/costs/{id}/reopen")
    public com.uav.cost.bean.CostRecord reopen(@PathVariable Long id,
                                               @RequestParam(defaultValue = "") String reason,
                            @org.springframework.web.bind.annotation.RequestHeader(value = "X-Auth-Role", required = false) String role) {
        requireRole(role, "FLEET", "ADMIN");
        return service.reopenLedger(id, reason);
    }

    @PostMapping("/costs/{id}/lock")
    public com.uav.cost.bean.CostRecord lock(@PathVariable Long id,
                            @org.springframework.web.bind.annotation.RequestHeader(value = "X-Auth-Role", required = false) String role) {
        requireRole(role, "FLEET", "ADMIN");
        return service.lock(id);
    }

    @PostMapping("/assessments/{id}/export")
    public com.uav.cost.bean.FleetAssessment exportAssess(@PathVariable Long id,
                              @RequestHeader(value = "X-Auth-Role", required = false) String role) {
        requireRole(role, "FLEET", "ADMIN");
        return service.exportAssessment(id);
    }

    /** 导出健康度报表 */
    @GetMapping(value = "/assessments/{id}/export.csv", produces = "text/csv;charset=UTF-8")
    public ResponseEntity<byte[]> exportCsv(@PathVariable Long id,
                                            @RequestHeader(value = "X-Auth-Role", required = false) String role) {
        requireRole(role, "FLEET", "ADMIN");
        com.uav.cost.bean.FleetAssessment fa = service.exportAssessment(id);
        String csv = service.healthReportCsv(fa.getId());
        String fileName = service.reportFileName(fa.getId());
        byte[] bytes = ("\ufeff" + csv).getBytes(StandardCharsets.UTF_8);
        return ResponseEntity.ok()
                .header(HttpHeaders.CONTENT_DISPOSITION, "attachment; filename=\"" + fileName + "\"")
                .contentType(MediaType.parseMediaType("text/csv;charset=UTF-8"))
                .body(bytes);
    }
    @ExceptionHandler(IllegalArgumentException.class)
    public ResponseEntity<String> badRequest(IllegalArgumentException e) {
        return ResponseEntity.badRequest().body(e.getMessage());
    }
}