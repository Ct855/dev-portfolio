package com.uav.maintenance.controller;

import com.uav.maintenance.bean.FaultRecord;
import com.uav.maintenance.bean.MaintenancePlan;
import com.uav.maintenance.bean.Notice;
import com.uav.maintenance.bean.WorkOrder;
import com.uav.maintenance.service.MaintenanceService;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.math.BigDecimal;
import java.util.List;
import java.util.Map;

@RestController
@RequestMapping("/api")
public class MaintenanceController {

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

    private final MaintenanceService service;

    public MaintenanceController(MaintenanceService service) {
        this.service = service;
    }

/** 保养计划 */
    @GetMapping("/plans")
    public List<MaintenancePlan> plans() {
        return service.listPlans();
    }

    /** 重新计算保养周期（双门限先到为准） */
    /** 新增保养计划 */
    @PostMapping("/plans")
    public MaintenancePlan addPlan(@RequestBody MaintenancePlan plan,
                                   @RequestHeader(value = "X-Auth-Role", required = false) String role) {
        requireRole(role, "FLEET", "ADMIN");
        return service.addPlan(plan);
    }

    @PostMapping("/plans/recalc")
    public Map<String, Object> recalc(@RequestParam(defaultValue = "") String droneCode,
                            @org.springframework.web.bind.annotation.RequestHeader(value = "X-Auth-Role", required = false) String role) {
        requireRole(role, "FLEET", "ADMIN");
        return service.recalc(droneCode);
    }
/** 提醒转工单 */
    @PostMapping("/plans/{id}/to-order")
    public WorkOrder toOrder(@PathVariable Long id,
                            @org.springframework.web.bind.annotation.RequestHeader(value = "X-Auth-Role", required = false) String role) {
        requireRole(role, "FLEET", "ADMIN");
        return service.toOrder(id);
    }

    @PostMapping("/plans/{id}/complete")
    public MaintenancePlan completePlan(@PathVariable Long id,
                                  @RequestParam(defaultValue = "") String orderNo,
                            @org.springframework.web.bind.annotation.RequestHeader(value = "X-Auth-Role", required = false) String role) {
        requireRole(role, "FLEET", "ADMIN");
        return service.completePlan(id, orderNo);
    }

    /** 确认提醒：临期/逾期 → 已确认 */
    @PostMapping("/plans/{id}/confirm")
    public MaintenancePlan confirmPlan(@PathVariable Long id,
                            @org.springframework.web.bind.annotation.RequestHeader(value = "X-Auth-Role", required = false) String role) {
        requireRole(role, "FLEET", "ADMIN");
        return service.confirmPlan(id);
    }

    /** 延期：临期/逾期/已确认 → 已延期 */
    @PostMapping("/plans/{id}/defer")
    public MaintenancePlan deferPlan(@PathVariable Long id,
                                     @RequestParam(defaultValue = "7") int days,
                            @org.springframework.web.bind.annotation.RequestHeader(value = "X-Auth-Role", required = false) String role) {
        requireRole(role, "FLEET", "ADMIN");
        return service.deferPlan(id, days);
    }


    /** 外部写入站内信（档案服务推送保单/年检到期提醒） */
    @PostMapping("/notices")
    public Notice createNotice(@RequestBody Notice n) {
        return service.createNotice(n);
    }

    /** 跨角色交接：给指定角色发站内信 */
    @PostMapping("/notices/notify")
    public Notice notifyRole(@RequestParam String role,
                             @RequestParam String title,
                             @RequestParam(defaultValue = "") String content,
                             @RequestParam(defaultValue = "") String droneCode,
                            @org.springframework.web.bind.annotation.RequestHeader(value = "X-Auth-Role", required = false) String authRole) {
        requireRole(authRole, "ENGINEER", "FLEET", "BATTERY", "ADMIN");
        return service.notifyRole(role, title, content, droneCode);
    }

    @GetMapping("/notices")
    public List<Notice> notices(@RequestParam(defaultValue = "false") boolean unreadOnly,
                                @RequestHeader(value = "X-Auth-Role", required = false) String role) {
        return service.notices(unreadOnly, role);
    }

    @PostMapping("/notices/{id}/read")
    public Notice readNotice(@PathVariable Long id) {
        return service.readNotice(id);
    }

    @GetMapping("/notices/summary")
    public Map<String, Object> noticeSummary(@RequestHeader(value = "X-Auth-Role", required = false) String role) {
        return service.noticeSummary(role);
    }

   /** 维修工单 */
    @GetMapping("/orders")
    public List<WorkOrder> orders(@RequestParam(defaultValue = "") String droneCode,
                                  @RequestParam(defaultValue = "") String status,
                                  @RequestParam(defaultValue = "") String from,
                                  @RequestParam(defaultValue = "") String to) {
        return service.listOrders(droneCode, status, from, to);
    }

    @GetMapping("/orders/{orderNo}")
    public WorkOrder order(@PathVariable String orderNo) {
        return service.getOrder(orderNo);
    }
/** 创建工单 */
    @PostMapping("/orders")
    public WorkOrder create(@RequestBody WorkOrder o,
                            @RequestHeader(value = "X-Auth-Role", required = false) String role) {
        requireRole(role, "ENGINEER", "ADMIN");
        return service.createOrder(o);
    }

    /** 关闭工单 */
    @PostMapping("/orders/{orderNo}/close")
    public WorkOrder close(@PathVariable String orderNo, @RequestParam double actualHours,
                            @RequestHeader(value = "X-Auth-Role", required = false) String role) {
        requireRole(role, "ENGINEER", "ADMIN");
        return service.closeOrder(orderNo, actualHours);
    }


    /** 待处理 → 待审批 */
    @PostMapping("/orders/{orderNo}/submit-approval")
    public WorkOrder submitApproval(@PathVariable String orderNo,
                                    @RequestHeader(value = "X-Auth-Role", required = false) String role) {
        requireRole(role, "ENGINEER", "ADMIN");
        return service.submitApproval(orderNo);
    }

    /** 待审批 → 维修中/ 已作废 */
    @PostMapping("/orders/{orderNo}/approve")
    public WorkOrder approve(@PathVariable String orderNo,
                             @RequestParam(defaultValue = "true") boolean approved,
                             @RequestParam(defaultValue = "") String approver,
                             @RequestParam(defaultValue = "") String remark,
                             @RequestHeader(value = "X-Auth-Role", required = false) String role) {
        requireRole(role, "FLEET", "ADMIN");
        return service.approve(orderNo, approved, approver, remark);
    }

    /** 待处理 → 维修中（ */
    @PostMapping("/orders/{orderNo}/start")
    public WorkOrder start(@PathVariable String orderNo,
                            @RequestHeader(value = "X-Auth-Role", required = false) String role) {
        requireRole(role, "ENGINEER", "ADMIN");
        return service.start(orderNo);
    }

    /** 维修中 → 检验中 */
    @PostMapping("/orders/{orderNo}/finish")
    public WorkOrder finish(@PathVariable String orderNo, @RequestParam double actualHours,
                            @RequestParam(defaultValue = "") String note,
                            @RequestHeader(value = "X-Auth-Role", required = false) String role) {
        requireRole(role, "ENGINEER", "ADMIN");
        return service.finish(orderNo, actualHours, note);
    }

    /** 检验中 → 待出库/ 维修中 */
    @PostMapping("/orders/{orderNo}/inspect")
    public WorkOrder inspect(@PathVariable String orderNo,
                             @RequestParam(defaultValue = "true") boolean passed,
                             @RequestParam(defaultValue = "") String remark,
                            @RequestHeader(value = "X-Auth-Role", required = false) String role) {
        requireRole(role, "ENGINEER", "ADMIN");
        return service.inspect(orderNo, passed, remark);
    }

    /** 待出库 → 已关闭 */
    /** 库存侧出库回调：推进工单到已关闭 */
    @PostMapping("/orders/{orderNo}/outbound-sync")
    public WorkOrder outboundSync(@PathVariable String orderNo,
                                  @RequestParam(defaultValue = "0") BigDecimal amount,
                                  @RequestHeader(value = "X-Auth-Role", required = false) String role) {
        requireRole(role, "BATTERY", "ENGINEER", "ADMIN");
        return service.outboundSync(orderNo, amount);
    }

    @PostMapping("/orders/{orderNo}/outbound")
    public WorkOrder outbound(@PathVariable String orderNo,
                            @RequestHeader(value = "X-Auth-Role", required = false) String role) {
        requireRole(role, "ENGINEER", "ADMIN");
        return service.outbound(orderNo);
    }

    /** 已关闭 → 已完成（费用归集 + 维修次数累计 + 归档） */
    @PostMapping("/orders/{orderNo}/complete")
    public WorkOrder complete(@PathVariable String orderNo,
                            @RequestHeader(value = "X-Auth-Role", required = false) String role) {
        requireRole(role, "ENGINEER", "ADMIN");
        return service.complete(orderNo);
    }

    /** 作废工单（状态机校验 + 跨服务释放预占） */
    @PostMapping("/orders/{orderNo}/cancel")
    public WorkOrder cancel(@PathVariable String orderNo,
                            @RequestParam(defaultValue = "") String reason,
                            @RequestHeader(value = "X-Auth-Role", required = false) String role) {
        requireRole(role, "ENGINEER", "FLEET", "ADMIN");
        return service.cancelOrder(orderNo, reason);
    }

/** 故障与可靠性 */
    @GetMapping("/faults")
    public List<FaultRecord> faults(@RequestParam(defaultValue = "") String droneCode) {
        return service.listFaults(droneCode);
    }

    @PostMapping("/faults")
    public FaultRecord addFault(@RequestBody FaultRecord f,
                                @RequestHeader(value = "X-Auth-Role", required = false) String role) {
        requireRole(role, "ENGINEER", "ADMIN");
        return service.addFault(f);
    }

    @GetMapping("/faults/stats")
    public Map<String, Object> faultStats(@RequestParam String from, @RequestParam String to) {
        return service.faultStats(from, to);
    }

    @PostMapping("/faults/{id}/confirm")
    public FaultRecord confirmFault(@PathVariable Long id,
                                    @RequestHeader(value = "X-Auth-Role", required = false) String role) {
        requireRole(role, "ENGINEER", "ADMIN");
        return service.confirmFault(id);
    }

    @PostMapping("/faults/{id}/link")
    public FaultRecord linkFault(@PathVariable Long id, @RequestParam String workOrderNo,
                                 @RequestHeader(value = "X-Auth-Role", required = false) String role) {
        requireRole(role, "ENGINEER", "ADMIN");
        return service.linkFault(id, workOrderNo);
    }


    @PostMapping("/faults/{id}/close")
    public FaultRecord closeFault(@PathVariable Long id,
                                  @RequestHeader(value = "X-Auth-Role", required = false) String role) {
        requireRole(role, "ENGINEER", "ADMIN");
        return service.closeFault(id);
    }

    @PostMapping("/faults/{id}/ignore")
    public FaultRecord ignoreFault(@PathVariable Long id, @RequestParam(defaultValue = "") String reason,
                                   @RequestHeader(value = "X-Auth-Role", required = false) String role) {
        requireRole(role, "ENGINEER", "FLEET", "ADMIN");
        return service.ignoreFault(id, reason);
    }


    /** 自动补偿重试（等价于每日定时任务，页面/测试可手动触发） */
    @PostMapping("/orders/auto-retry")
    public Map<String, Object> autoRetry(
                            @org.springframework.web.bind.annotation.RequestHeader(value = "X-Auth-Role", required = false) String role) {
        requireRole(role, "ENGINEER", "ADMIN");
        return service.autoRetryReserves();
    }

    @PostMapping("/orders/{orderNo}/retry-reserve")
    public WorkOrder retryReserve(@PathVariable String orderNo,
                            @org.springframework.web.bind.annotation.RequestHeader(value = "X-Auth-Role", required = false) String role) {
        requireRole(role, "ENGINEER", "ADMIN");
        return service.retryReserve(orderNo);
    }

    @PostMapping("/orders/{orderNo}/retry-outbound")
    public WorkOrder retryOutbound(@PathVariable String orderNo,
                            @org.springframework.web.bind.annotation.RequestHeader(value = "X-Auth-Role", required = false) String role) {
        requireRole(role, "ENGINEER", "ADMIN");
        return service.retryOutbound(orderNo);
    }


    @GetMapping("/orders/{orderNo}/requirements")
    public Map<String, Object> requirements(@PathVariable String orderNo) {
        return service.requirements(orderNo);
    }

    @GetMapping("/orders/open")
    public boolean hasOpen(@RequestParam String droneCode) {
        return service.hasOpen(droneCode);
    }

    @GetMapping("/metrics")
    public Map<String, Object> metrics(@RequestParam String from, @RequestParam String to) {
        return service.metrics(from, to);
    }

    @ExceptionHandler(IllegalArgumentException.class)
    public ResponseEntity<String> badRequest(IllegalArgumentException e) {
        return ResponseEntity.badRequest().body(e.getMessage());
    }
}
