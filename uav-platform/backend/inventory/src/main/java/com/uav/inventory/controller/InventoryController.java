package com.uav.inventory.controller;

import com.uav.inventory.service.InventoryService;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.Map;

@RestController
@RequestMapping("/api")
public class InventoryController {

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

    private final InventoryService service;

    public InventoryController(InventoryService service) {
        this.service = service;
    }


    @GetMapping("/parts")
    public List<com.uav.inventory.bean.Part> parts() {
        return service.listParts();
    }

    /** 库存流水 */
    @GetMapping("/movements")
    public List<com.uav.inventory.bean.StockMovement> movements(@RequestParam(defaultValue = "") String partNo) {
        return service.listMovements(partNo);
    }

    @GetMapping("/reserves")
    public List<com.uav.inventory.bean.ReserveRecord> reserves() {
        return service.listReserves();
    }

    /** 按工单号查预占单状态 */
    @GetMapping("/parts/reserve")
    public Map<String, Object> reserveInfo(@RequestParam String orderNo) {
        return service.reserveInfo(orderNo);
    }

    /** 预占配件 */
    @PostMapping("/parts/reserve")
    public Map<String, Object> reserve(@RequestBody ReserveBody body,
                            @org.springframework.web.bind.annotation.RequestHeader(value = "X-Auth-Role", required = false) String role) {
        requireRole(role, "BATTERY", "ENGINEER", "ADMIN");
        return service.reserve(body.orderNo(), body.lines() == null
                ? List.of()
                : body.lines().stream().map(l -> new InventoryService.LineReq(l.partNo(), l.qty())).toList());
    }

    @PostMapping("/parts/dispatch")
    public Map<String, Object> dispatch(@RequestParam String orderNo,
                            @org.springframework.web.bind.annotation.RequestHeader(value = "X-Auth-Role", required = false) String role) {
        requireRole(role, "BATTERY", "ENGINEER", "ADMIN");
        return service.dispatch(orderNo);
    }

    @PostMapping("/parts/release")
    public Map<String, Object> release(@RequestParam String orderNo,
                            @org.springframework.web.bind.annotation.RequestHeader(value = "X-Auth-Role", required = false) String role) {
        requireRole(role, "BATTERY", "ENGINEER", "ADMIN");
        return service.release(orderNo);
    }


    /** 补货入库：补货中 → 在库可用 */
    @PostMapping("/parts/{partNo}/restock")
    public com.uav.inventory.bean.Part restock(@PathVariable String partNo,
                                               @RequestParam(defaultValue = "1") int qty,
                                   @RequestHeader(value = "X-Auth-Role", required = false) String role) {
        requireRole(role, "BATTERY", "ENGINEER", "ADMIN");
        return service.restock(partNo, qty);
    }

    /** 回滚迁移：已出库 → 在库可用（退库） */
    @PostMapping("/parts/{partNo}/return-to-stock")
    public com.uav.inventory.bean.Part returnToStock(@PathVariable String partNo,
                              @RequestParam(defaultValue = "0") int qty,
                                    @RequestHeader(value = "X-Auth-Role", required = false) String role) {
        requireRole(role, "BATTERY", "ADMIN");
        return service.returnToStock(partNo, qty);
    }

    /** 核销：已出库 → 已核销 */
    @PostMapping("/parts/{partNo}/write-off")
    public com.uav.inventory.bean.Part writeOff(@PathVariable String partNo,
                                                @RequestParam(defaultValue = "") String reason,
                                      @RequestHeader(value = "X-Auth-Role", required = false) String role) {
        requireRole(role, "BATTERY", "ADMIN");
        return service.writeOff(partNo, reason);
    }


    public record ReserveBody(String orderNo, List<Line> lines) {}

    public record Line(String partNo, int qty) {}

    @ExceptionHandler(IllegalArgumentException.class)
    public ResponseEntity<String> badRequest(IllegalArgumentException e) {
        return ResponseEntity.badRequest().body(e.getMessage());
    }
}

