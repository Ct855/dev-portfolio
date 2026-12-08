package com.uav.maintenance.service;

import com.uav.maintenance.bean.FaultCategory;
import com.uav.maintenance.bean.FaultRecord;
import com.uav.maintenance.bean.FaultStatus;
import com.uav.maintenance.bean.MaintenancePlan;
import com.uav.maintenance.bean.Notice;
import com.uav.maintenance.bean.PartLine;
import com.uav.maintenance.bean.PlanStatus;
import com.uav.maintenance.bean.WorkOrder;
import com.uav.maintenance.bean.WorkOrderStatus;
import com.uav.maintenance.dao.FaultRepository;
import com.uav.maintenance.dao.NoticeRepository;
import com.uav.maintenance.dao.PlanRepository;
import com.uav.maintenance.dao.WorkOrderRepository;
import com.uav.maintenance.remote.ArchiveClient;
import com.uav.maintenance.remote.CostClient;
import com.uav.maintenance.remote.InventoryClient;
import feign.FeignException;
import org.springframework.stereotype.Service;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

@Service
public class MaintenanceService {

    private final FaultRepository faultRepo;
    private final PlanRepository planRepo;
    private final WorkOrderRepository orderRepo;
    private final NoticeRepository noticeRepo;
    private final InventoryClient inventoryClient;
    private final CostClient costClient;
    private final ArchiveClient archiveClient;

    public MaintenanceService(FaultRepository faultRepo, PlanRepository planRepo, WorkOrderRepository orderRepo,
                              NoticeRepository noticeRepo,
                              InventoryClient inventoryClient, CostClient costClient,
                              ArchiveClient archiveClient) {
        this.faultRepo = faultRepo;
        this.planRepo = planRepo;
        this.orderRepo = orderRepo;
        this.noticeRepo = noticeRepo;
        this.inventoryClient = inventoryClient;
        this.costClient = costClient;
        this.archiveClient = archiveClient;
    }


    public List<MaintenancePlan> listPlans() {
        return planRepo.findAllByOrderByDroneCode();
    }

    /** 重新计算保养周期（双门限：日历间隔 / 飞行小时，先到为准） */
    /** 新增保养计划：同设备同级别只能有一条 */
    public MaintenancePlan addPlan(MaintenancePlan req) {
        if (req.getDroneCode() == null || req.getDroneCode().isBlank()) {
            throw new IllegalArgumentException("设备编号不能为空");
        }
        String code = req.getDroneCode().trim();
        ArchiveClient.DroneView dv;
        try {
            dv = archiveClient.drones().stream()
                    .filter((d) -> code.equals(d.code())).findFirst()
                    .orElseThrow(() -> new IllegalArgumentException("设备不存在：" + code));
        } catch (FeignException e) {
            throw new IllegalArgumentException("档案服务不可用（设备校验失败）：" + e.contentUTF8());
        }
        if ("报废".equals(dv.status())) {
            throw new IllegalArgumentException("设备已报废，不能新增保养计划");
        }
        String level = req.getLevel() == null || req.getLevel().isBlank() ? "一级" : req.getLevel().trim();
        if (!List.of("一级", "二级", "三级").contains(level)) {
            throw new IllegalArgumentException("保养级别只能是 一级 / 二级 / 三级");
        }
        if (planRepo.findByDroneCode(code).stream().anyMatch((p) -> level.equals(p.getLevel()))) {
            throw new IllegalArgumentException(code + " 已存在「" + level + "」保养计划，不能重复新增");
        }
        MaintenancePlan p = new MaintenancePlan();
        p.setDroneCode(code);
        p.setLevel(level);
        p.setCalendarIntervalDays(req.getCalendarIntervalDays() == null || req.getCalendarIntervalDays() <= 0
                ? (("一级".equals(level)) ? 90 : 180) : req.getCalendarIntervalDays());
        p.setHoursInterval(req.getHoursInterval() == null || req.getHoursInterval() <= 0
                ? (("一级".equals(level)) ? 50 : 100) : req.getHoursInterval());
        p.setLastDoneAt(req.getLastDoneAt() == null ? LocalDate.now() : req.getLastDoneAt());
        // 未填或填 0 时按设备当前累计小时数作为上次保养小时，避免余量被算成 0
        double hoursNow = dv.totalHours() == null ? 0.0 : dv.totalHours();
        Double reqLastHours = req.getLastDoneHours();
        double lastDoneHours = (reqLastHours == null || reqLastHours <= 0) ? hoursNow : reqLastHours;
        p.setLastDoneHours(lastDoneHours);

        // 新增时即按双门限算出到期日与余量，避免页面上“全满”要手点重算
        java.time.LocalDate due = p.getLastDoneAt().plusDays(p.getCalendarIntervalDays());
        double cur = dv.totalHours() == null ? 0.0 : dv.totalHours();
        double last = p.getLastDoneHours() == null ? 0.0 : p.getLastDoneHours();
        int usedHours = (int) Math.max(0, Math.round(cur - last));
        p.setNextDueAt(due);
        p.setRemainingDays((int) ChronoUnit.DAYS.between(LocalDate.now(), due));
        p.setRemainingHours(Math.max(0, (p.getHoursInterval() == null ? 0 : p.getHoursInterval()) - usedHours));
        boolean overdue = p.getRemainingDays() <= 0 || p.getRemainingHours() <= 0;
        boolean near = p.getRemainingDays() <= 7 || p.getRemainingHours() <= 10;
        p.setRemindLevel(overdue ? "逾期" : near ? "临期" : "正常");
        p.setStatus(PlanStatus.ofRemindLevel(p.getRemindLevel()));
        p.setNote("手工新增计划（已按双门限计算到期日与余量）");
        return planRepo.save(p);
    }


    public Map<String, Object> recalc(String droneCode) {
        List<ArchiveClient.DroneView> drones;
        try {
            drones = archiveClient.drones();
        } catch (FeignException e) {
            throw new IllegalArgumentException("档案服务不可用（无法获取累计飞行时长）：" + e.contentUTF8());
        }
        Map<String, Double> hoursMap = new java.util.HashMap<>();
        for (ArchiveClient.DroneView d : drones) {
            hoursMap.put(d.code(), d.totalHours() == null ? 0 : d.totalHours());
        }

        List<MaintenancePlan> plans = (droneCode == null || droneCode.isBlank())
                ? planRepo.findAllByOrderByDroneCode()
                : planRepo.findByDroneCode(droneCode.trim());

        for (MaintenancePlan p : plans) {
            double cur = hoursMap.getOrDefault(p.getDroneCode(), 0.0);
            double last = p.getLastDoneHours() == null ? 0 : p.getLastDoneHours();
            double used = Math.max(0, cur - last);
            p.setRemainingHours((int) Math.max(0, p.getHoursInterval() - used));

            LocalDate due = p.getLastDoneAt() == null
                    ? LocalDate.now()
                    : p.getLastDoneAt().plusDays(p.getCalendarIntervalDays());

            // 延期期内的计划：到期日与余量以延期日为准，重算不得把延期作废
            boolean deferring = PlanStatus.DEFERRED.equals(p.getStatus())
                    && p.getDeferredTo() != null
                    && !LocalDate.now().isAfter(p.getDeferredTo());
            if (deferring) {
                due = p.getDeferredTo();
                p.setNextDueAt(due);
                p.setRemainingDays((int) ChronoUnit.DAYS.between(LocalDate.now(), due));
                p.setRemainingHours(p.getHoursInterval() == null ? 0 : p.getHoursInterval());
                p.setRemindLevel("正常");
            } else {
                p.setNextDueAt(due);
                p.setRemainingDays((int) ChronoUnit.DAYS.between(LocalDate.now(), due));

                boolean overdue = p.getRemainingDays() <= 0 || p.getRemainingHours() <= 0;
                boolean near = p.getRemainingDays() <= 7 || p.getRemainingHours() <= 10;
                p.setRemindLevel(overdue ? "逾期" : near ? "临期" : "正常");
            }

            // 生命周期状态：已转工单/已完成 保持
            String st = p.getStatus() == null ? PlanStatus.NORMAL : p.getStatus();
            boolean keep = PlanStatus.TO_ORDER.equals(st)
                    || (PlanStatus.DONE.equals(st) && LocalDate.now().equals(p.getLastDoneAt()))
                    || (PlanStatus.DEFERRED.equals(st) && p.getDeferredTo() != null
                    && !LocalDate.now().isAfter(p.getDeferredTo()));
            if (!keep) {
                p.setStatus(PlanStatus.ofRemindLevel(p.getRemindLevel()));
            }
            planRepo.save(p);

            // 逾期 → 标记“建议停飞”并置设备停飞
            // 只在“进入逾期”的当次触发
            if ("逾期".equals(p.getRemindLevel()) && !PlanStatus.OVERDUE.equals(st)) {
                if (p.getNote() == null || !p.getNote().contains("建议停飞")) {
                    p.setNote(appendNote(p.getNote(), "保养逾期，标记建议停飞"));
                }
                try {
                    archiveClient.changeStatus(p.getDroneCode(), "停飞");
                    p.setNote(appendNote(p.getNote(), "已置停飞"));
                } catch (RuntimeException e) {
                    // 设备已在停飞/报废等不允许再变更的场景，不记为失败
                    p.setNote(appendNote(p.getNote(), "未变更停飞（" + e.getMessage() + "）"));
                }
                planRepo.save(p);
            }

            // 站内信推送：临期/逾期计划（同日同级别不重复推送）
            if (!PlanStatus.NORMAL.equals(p.getRemindLevel())
                    && !noticeRepo.existsByPlanIdAndLevelAndCreatedAt(p.getId(), p.getRemindLevel(), LocalDate.now())) {
                Notice n = new Notice();
                n.setPlanId(p.getId());
                n.setDroneCode(p.getDroneCode());
                n.setLevel(p.getRemindLevel());
                n.setTitle(p.getDroneCode() + " " + p.getLevel() + "保养" + p.getRemindLevel());
                n.setContent(String.format("剩余天数 %d 天、剩余小时 %d h（双门限先到为准），到期日 %s",
                        p.getRemainingDays(), p.getRemainingHours(), p.getNextDueAt()));
                n.setReadFlag(false);
                n.setCreatedAt(LocalDate.now());
                noticeRepo.save(n);
            }
        }

        Map<String, Object> m = new LinkedHashMap<>();
        m.put("recalculated", plans.size());
        m.put("message", "已按双门限（日历/飞行小时先到为准）重算");
        return m;
    }

    /** 提醒转工单：生成保养工单（仅临期/逾期/已确认/已延期可转） */
    public WorkOrder toOrder(Long planId) {
        MaintenancePlan p = planRepo.findById(planId)
                .orElseThrow(() -> new IllegalArgumentException("无此保养计划 #" + planId));
        PlanStatus.check(p.getStatus(), PlanStatus.TO_ORDER);
        WorkOrder o = new WorkOrder();
        o.setType("保养");
        o.setDroneCode(p.getDroneCode());
        o.setItems(p.getLevel() + "保养（由到期提醒生成）");
        o.setPriority("中");
        o.setPlannedHours(2.0);
        o.setLaborRate(BigDecimal.valueOf(80));
        WorkOrder created = createOrder(o);
        p.setStatus(PlanStatus.TO_ORDER);
        p.setNote(appendNote(p.getNote(), "已转工单 " + created.getOrderNo()));
        planRepo.save(p);
        notifyRole("ENGINEER", "保养计划已转工单", "计划 #" + p.getId() + "（" + p.getDroneCode()
                + "）已生成维修工单 " + created.getOrderNo() + "，请维修工程师处理", p.getDroneCode());
        return created;
    }

    /** 提醒处理：登记完成保养（转工单的计划必须等工单闭环） */
    public MaintenancePlan completePlan(Long planId, String orderNo) {
        MaintenancePlan p = planRepo.findById(planId)
                .orElseThrow(() -> new IllegalArgumentException("无此保养计划 #" + planId));
        if (PlanStatus.DEFERRED.equals(p.getStatus()) && p.getDeferredTo() != null
                && LocalDate.now().isBefore(p.getDeferredTo())) {
            throw new IllegalArgumentException("该计划已延期至 " + p.getDeferredTo()
                    + "，延期期间不能登记完成；到期后再登记，或直接转维修工单");
        }
        if (PlanStatus.TO_ORDER.equals(p.getStatus())) {
            String no = (orderNo == null || orderNo.isBlank()) ? orderNoInNote(p.getNote()) : orderNo.trim();
            if (no == null) {
                throw new IllegalArgumentException("该计划已转保养工单，请到「维修工单」完成并归档后再登记完成");
            }
            WorkOrder o = orderRepo.findByOrderNo(no)
                    .orElseThrow(() -> new IllegalArgumentException("未找到工单 " + no));
            if (!WorkOrderStatus.CLOSED.equals(o.getStatus()) && !WorkOrderStatus.COMPLETED.equals(o.getStatus())) {
                throw new IllegalArgumentException("工单 " + no + " 尚未闭环（当前：" + o.getStatus() + "），请先在维修工单中完成");
            }
            if (!p.getDroneCode().equals(o.getDroneCode())) {
                throw new IllegalArgumentException("工单 " + no + " 与计划的设备编号不一致");
            }
        }
        markPlanDone(p, "登记完成保养");
        if (orderNo != null && !orderNo.isBlank()) {
            WorkOrder o = getOrder(orderNo);
            o.setNote("保养已完成登记（计划 #" + planId + "）：" + o.getNote());
            orderRepo.save(o);
        }
        return p;
    }

    /** 计划置为已完成：刷新保养基准并解除因逾期产生的停飞 */
    private void markPlanDone(MaintenancePlan p, String note) {
        double curHours = planRepo.findByDroneCode(p.getDroneCode()).stream()
                .mapToDouble(x -> x.getLastDoneHours() == null ? 0 : x.getLastDoneHours())
                .max().orElse(0);
        p.setLastDoneAt(LocalDate.now());
        p.setLastDoneHours(curHours);
        p.setStatus(PlanStatus.DONE);
        p.setDeferredTo(null);
        // 完成即开启新周期：下次到期 = 完成日 + 日历间隔，余量恢复为满值
        if (p.getCalendarIntervalDays() != null) {
            p.setNextDueAt(LocalDate.now().plusDays(p.getCalendarIntervalDays()));
            p.setRemainingDays(p.getCalendarIntervalDays());
        }
        if (p.getHoursInterval() != null) {
            p.setRemainingHours(p.getHoursInterval());
        }
        p.setRemindLevel("正常");
        p.setNote(appendNote(p.getNote(), note));
        planRepo.save(p);
        try {
            String cur = archiveClient.drones().stream()
                    .filter(d -> p.getDroneCode().equals(d.code()))
                    .map(ArchiveClient.DroneView::status).findFirst().orElse(null);
            if ("停飞".equals(cur)) {
                archiveClient.changeStatus(p.getDroneCode(), "在用");
                p.setNote(appendNote(p.getNote(), "保养完成，解除停飞"));
                planRepo.save(p);
            }
        } catch (RuntimeException ignored) {
            // 档案服务不可用时忽略
        }
    }

    /** 校验设备在档案服务中存在（跨服务） */
    private void requireDrone(String droneCode) {
        try {
            archiveClient.drones().stream()
                    .filter(d -> droneCode.equals(d.code())).findFirst()
                    .orElseThrow(() -> new IllegalArgumentException("设备不存在：" + droneCode));
        } catch (FeignException e) {
            throw new IllegalArgumentException("档案服务不可用（设备校验失败）：" + e.contentUTF8());
        }
    }

    /** 从计划备注里取关联工单号 */
    private String orderNoInNote(String note) {
        if (note == null) return null;
        java.util.regex.Matcher m = java.util.regex.Pattern.compile("WO\\d+").matcher(note);
        return m.find() ? m.group() : null;
    }


    public List<WorkOrder> listOrders(String droneCode, String status, String from, String to) {
        List<String> statuses = splitStatus(status);
        boolean hasRange = from != null && !from.isBlank() && to != null && !to.isBlank();
        if (!statuses.isEmpty() && hasRange) {
            return orderRepo.findByStatusInAndCloseAtBetweenOrderByCloseAtDesc(
                    statuses, LocalDate.parse(from), LocalDate.parse(to));
        }
        if (!statuses.isEmpty()) {
            return statuses.size() == 1
                    ? orderRepo.findByStatusOrderByCreatedAtDesc(statuses.get(0))
                    : orderRepo.findByStatusInOrderByCreatedAtDesc(statuses);
        }
        if (droneCode != null && !droneCode.isBlank()) {
            return orderRepo.findByDroneCodeOrderByCreatedAtDesc(droneCode.trim());
        }
        return orderRepo.findAllByOrderByCreatedAtDesc();
    }

    private List<String> splitStatus(String status) {
        if (status == null || status.isBlank()) {
            return List.of();
        }
        return Arrays.stream(status.split("[,，]"))
                .map(String::trim).filter(s -> !s.isEmpty()).toList();
    }

    public WorkOrder getOrder(String orderNo) {
        return orderRepo.findByOrderNo(orderNo)
                .orElseThrow(() -> new IllegalArgumentException("无此工单：" + orderNo));
    }

    /** 创建工单：状态=待处理 */
    public WorkOrder createOrder(WorkOrder o) {
        if (o.getDroneCode() == null || o.getDroneCode().isBlank()) {
            throw new IllegalArgumentException("设备编号不能为空");
        }
        // 设备必须存在且未报废
        try {
            String code = o.getDroneCode().trim();
            ArchiveClient.DroneView dv = archiveClient.drones().stream()
                    .filter(d -> code.equals(d.code())).findFirst()
                    .orElseThrow(() -> new IllegalArgumentException("设备不存在：" + code));
            if ("报废".equals(dv.status())) {
                throw new IllegalArgumentException("设备已报废，不能创建维修工单");
            }
        } catch (FeignException e) {
            throw new IllegalArgumentException("档案服务不可用（设备校验失败）：" + e.contentUTF8());
        }
        // 配件行补齐名称与单价（前端只传了配件号时，按库存价格回填，保证高价值判定有效）
        if (o.getLines() != null && !o.getLines().isEmpty()) {
            java.util.List<InventoryClient.PartView> stock;
            try {
                stock = inventoryClient.parts();
            } catch (FeignException e) {
                throw new IllegalArgumentException("备件库存服务不可用（配件单价校验失败）：" + e.contentUTF8());
            }
            for (PartLine line : o.getLines()) {
                if (line.getPartNo() == null || line.getPartNo().isBlank()) continue;
                InventoryClient.PartView pv = stock.stream()
                        .filter(p -> line.getPartNo().equals(p.partNo()))
                        .findFirst()
                        .orElseThrow(() -> new IllegalArgumentException("配件不存在：" + line.getPartNo()));
                if (line.getName() == null || line.getName().isBlank()) line.setName(pv.name());
                if (line.getUnitPrice() == null || line.getUnitPrice().compareTo(BigDecimal.ZERO) <= 0) {
                    line.setUnitPrice(pv.unitPrice() == null ? BigDecimal.ZERO : pv.unitPrice());
                }
                if (line.getQty() == null || line.getQty() <= 0) line.setQty(1);
            }
        }
        if (o.getItems() == null || o.getItems().isBlank()) o.setItems("综合检修");
        if (o.getPriority() == null || o.getPriority().isBlank()) o.setPriority("中");
        if (o.getPlannedHours() == null) o.setPlannedHours(0.0);
        if (o.getActualHours() == null) o.setActualHours(0.0);
        if (o.getLaborRate() == null) o.setLaborRate(BigDecimal.valueOf(80));
        if (o.getPartsCost() == null) o.setPartsCost(BigDecimal.ZERO);
        if (o.getLines() == null) o.setLines(new ArrayList<>());
        for (PartLine l : o.getLines()) {
            if (l.getQty() == null || l.getQty() < 1) {
                throw new IllegalArgumentException("配件 " + l.getPartNo() + " 数量至少为 1");
            }
            if (l.getOldPartDisposal() == null || l.getOldPartDisposal().isBlank()) {
                throw new IllegalArgumentException("配件 " + l.getPartNo()
                        + " 必须登记旧件去向（报废/返修/留存）");
            }
            if (!List.of("报废", "返修", "留存").contains(l.getOldPartDisposal())) {
                throw new IllegalArgumentException("配件 " + l.getPartNo()
                        + " 旧件去向只能是 报废/返修/留存，当前：" + l.getOldPartDisposal());
            }
        }

        o.setId(null);
        o.setOrderNo(String.format("WO%05d", orderRepo.count() + 1));
        o.setStatus(WorkOrderStatus.PENDING);
        o.setCreatedAt(LocalDate.now());
        WorkOrder saved = orderRepo.save(o);

        if (!o.getLines().isEmpty()) {
            try {
                InventoryClient.ReserveRequest req = new InventoryClient.ReserveRequest(
                        saved.getOrderNo(),
                        o.getLines().stream()
                                .map(l -> new InventoryClient.Line(l.getPartNo(), l.getQty()))
                                .toList());
                InventoryClient.ReserveResult r = inventoryClient.reserve(req);
                if (r.ok()) {
                    saved.setReserveNo(r.reserveNo());
                    saved.setNote("配件已预占：" + r.reserveNo());
                } else {
                    saved.setNote("缺件：" + String.join("；", r.shortages()));
                }
            } catch (FeignException e) {
                saved.setNote("库存服务预占失败：" + e.contentUTF8());
            }
            saved = orderRepo.save(saved);
        }
        return saved;
    }

    /** 提交审批：待处理 → 待审批 */
    public WorkOrder submitApproval(String orderNo) {
        WorkOrder o = getOrder(orderNo);
        if (!o.isNeedApproval()) {
            throw new IllegalArgumentException("该工单无需审批（无高价值配件、非大修/改装），可直接开工");
        }
        WorkOrderStatus.check(o.getStatus(), WorkOrderStatus.PENDING_APPROVAL);
        o.setStatus(WorkOrderStatus.PENDING_APPROVAL);
        notifyRole("FLEET", "维修工单待审批", "工单 " + orderNo + "（" + o.getDroneCode()
                + "）已提交审批，请机队管理员审核", o.getDroneCode());
        o.setNote(appendNote(o.getNote(), "已提交审批"));
        return orderRepo.save(o);
    }

    /** 审批：批准 → 维修中 */
    public WorkOrder approve(String orderNo, boolean approved, String approver, String remark) {
        WorkOrder o = getOrder(orderNo);
        if (!WorkOrderStatus.PENDING_APPROVAL.equals(o.getStatus())) {
            throw new IllegalArgumentException("工单状态为「" + o.getStatus() + "」，仅待审批工单可审批");
        }
        o.setApprover(approver == null || approver.isBlank() ? "系统" : approver);
        o.setApproveAt(LocalDate.now());
        notifyRole("ENGINEER", approved ? "维修工单已批准" : "维修工单被驳回",
                "工单 " + orderNo + "（" + o.getDroneCode() + "）审批结果：" + (approved ? "批准，可开工" : "驳回"),
                o.getDroneCode());
        if (approved) {
            WorkOrderStatus.check(o.getStatus(), WorkOrderStatus.REPAIRING);
            o.setStatus(WorkOrderStatus.REPAIRING);
            o.setNote(appendNote(o.getNote(), "审批通过（" + o.getApprover() + "）" + (remark == null ? "" : "：" + remark)));
        } else {
            WorkOrderStatus.check(o.getStatus(), WorkOrderStatus.CANCELED);
            o.setStatus(WorkOrderStatus.CANCELED);
            o.setNote(appendNote(o.getNote(), "审批驳回（" + o.getApprover() + "）" + (remark == null ? "" : "：" + remark)));
            releaseReserve(o);
        }
        return orderRepo.save(o);
    }

    /** 直接开工：待处理 → 维修中（无需审批的场景） */
    public WorkOrder start(String orderNo) {
        WorkOrder o = getOrder(orderNo);
        if (MaintenanceService.mustApprove(o)) {
            throw new IllegalArgumentException("该工单含高价值配件或属大修/改装，需先送审再开工");
        }
        WorkOrderStatus.check(o.getStatus(), WorkOrderStatus.REPAIRING);
        o.setStatus(WorkOrderStatus.REPAIRING);
        o.setNote(appendNote(o.getNote(), "已开工"));
        return orderRepo.save(o);
    }

    /** 维修完成：维修中 → 检验中（登记实际工时） */
    public WorkOrder finish(String orderNo, double actualHours, String note) {
        WorkOrder o = getOrder(orderNo);
        if (actualHours < 0) throw new IllegalArgumentException("实际工时不能为负");
        WorkOrderStatus.check(o.getStatus(), WorkOrderStatus.INSPECTING);
        double planned = o.getPlannedHours() == null ? 0 : o.getPlannedHours();
        if (planned > 0) {
            double dev = Math.abs(actualHours - planned) / planned;
            if (dev > 0.5 && (note == null || note.isBlank())) {
                throw new IllegalArgumentException("工时偏差 " + Math.round(dev * 100)
                        + "%，超过 50%，请填写偏差说明后重新提交");
            }
        }
        o.setActualHours(actualHours);
        o.setStatus(WorkOrderStatus.INSPECTING);
        o.setNote(appendNote(o.getNote(), "维修完成，待检验"
                + (note == null || note.isBlank() ? "" : "（偏差说明：" + note + "）")));
        return orderRepo.save(o);
    }

    /** 质量检验：合格 → 待出库 */
    /** 质量检验：合格后，有配件 → 待出库；无配件（保养/免换件）→ 直接关闭归档 */
    public WorkOrder inspect(String orderNo, boolean passed, String remark) {
        WorkOrder o = getOrder(orderNo);
        String target = passed ? WorkOrderStatus.PENDING_OUT : WorkOrderStatus.REPAIRING;
        WorkOrderStatus.check(o.getStatus(), target);
        o.setInspectResult(passed ? "合格" : "不合格");
        o.setInspectAt(LocalDate.now());
        o.setStatus(target);
        o.setNote(appendNote(o.getNote(), (passed ? "检验合格" : "检验不合格退回")
                + (remark == null || remark.isBlank() ? "" : "：" + remark)));
        if (passed && hasParts(o)) {
            notifyRole("BATTERY", "工单待配件出库", "工单 " + orderNo + "（" + o.getDroneCode()
                    + "）检验合格，请备件管理员出库", o.getDroneCode());
        }
        if (passed && !hasParts(o)) {
            WorkOrderStatus.check(o.getStatus(), WorkOrderStatus.CLOSED);
            o.setStatus(WorkOrderStatus.CLOSED);
            o.setCloseAt(LocalDate.now());
            o.setOutboundAt(LocalDate.now());
            o.setNote(appendNote(o.getNote(), "无配件（保养/免换件），检验合格直接归档"));
            notifyRole("FLEET", "工单已归档（无配件）", "工单 " + orderNo + "（" + o.getDroneCode()
                    + "）检验合格且无配件，已直接归档", o.getDroneCode());
            orderRepo.save(o);
            syncFaultRepairHours(o);
            return o;
        }
        return orderRepo.save(o);
    }

    /** 是否必须先审批（高价值配件 / 大修改装） */
    static boolean mustApprove(WorkOrder o) {
        return o != null && o.isNeedApproval();
    }

    /** 工单是否涉及配件（决定检验后是否需要走出库） */
    private boolean hasParts(WorkOrder o) {
        if (o.getLines() != null && !o.getLines().isEmpty()) return true;
        return o.getReserveNo() != null && !o.getReserveNo().isBlank();
    }

    /** 库存侧已出库的回调：待出库 → 已关闭（不再重复扣减库存） */
    public WorkOrder outboundSync(String orderNo, BigDecimal amount) {
        WorkOrder o = getOrder(orderNo);
        if (WorkOrderStatus.CLOSED.equals(o.getStatus()) || WorkOrderStatus.COMPLETED.equals(o.getStatus())) {
            return o;
        }
        if (!WorkOrderStatus.PENDING_OUT.equals(o.getStatus())) {
            throw new IllegalArgumentException("工单状态为「" + o.getStatus() + "」，仅待出库可同步出库结果");
        }
        o.setStatus(WorkOrderStatus.CLOSED);
        o.setCloseAt(LocalDate.now());
        o.setOutboundAt(LocalDate.now());
        o.setPartsCost(amount == null ? BigDecimal.ZERO : amount);
        o.setNote(appendNote(o.getNote(), "库存侧已出库，工单自动关闭（配件费 " + o.getPartsCost() + "）"));
        WorkOrder savedSync = orderRepo.save(o);
        syncFaultRepairHours(savedSync);
        return savedSync;
    }

    /** 配件出库：待出库 → 已关闭（预占转出库，回填配件费） */
    public WorkOrder outbound(String orderNo) {
        WorkOrder o = getOrder(orderNo);
        WorkOrderStatus.check(o.getStatus(), WorkOrderStatus.CLOSED);
        boolean dispatched = true;
        if (o.getReserveNo() != null && !o.getReserveNo().isBlank()) {
            // 先核对预占单：若库存侧已直接出库，则不再重复调用，直接推进工单
            boolean alreadyOut = false;
            try {
                InventoryClient.ReserveInfo info = inventoryClient.reserveInfo(orderNo);
                if (info != null && "已出库".equals(info.status())) {
                    o.setPartsCost(info.amount() == null ? BigDecimal.ZERO : info.amount());
                    o.setNote(appendNote(o.getNote(), "库存此前已出库，工单直接推进（出库金额 " + o.getPartsCost() + "）"));
                    alreadyOut = true;
                }
            } catch (RuntimeException ignored) {
                // 查询失败不影响后续正常出库
            }
            if (!alreadyOut) {
                try {
                    InventoryClient.ReserveResult r = inventoryClient.dispatch(orderNo);
                    if (r.ok()) {
                        o.setPartsCost(r.amount() == null ? BigDecimal.ZERO : r.amount());
                        o.setNote(appendNote(o.getNote(), "配件已出库，出库金额 " + o.getPartsCost()));
                    } else {
                        dispatched = false;
                        o.setNote(appendNote(o.getNote(), "出库失败：" + r.shortages() + "（停留在待出库，可重试）"));
                    }
                } catch (FeignException e) {
                    // 并发/状态竞争时再兜一次：预占单实际已出库则视为成功
                    InventoryClient.ReserveInfo info = null;
                    try { info = inventoryClient.reserveInfo(orderNo); } catch (RuntimeException ignored) { }
                    if (info != null && "已出库".equals(info.status())) {
                        o.setPartsCost(info.amount() == null ? BigDecimal.ZERO : info.amount());
                        o.setNote(appendNote(o.getNote(), "库存已在其它入口出库，工单同步推进（出库金额 " + o.getPartsCost() + "）"));
                    } else {
                        dispatched = false;
                        o.setNote(appendNote(o.getNote(), "库存服务出库失败：" + e.contentUTF8() + "（停留在待出库，可重试）"));
                    }
                }
            }
        }
        if (dispatched) {
            o.setStatus(WorkOrderStatus.CLOSED);
            o.setCloseAt(LocalDate.now());
            o.setOutboundAt(LocalDate.now());
        }
        WorkOrder savedOut = orderRepo.save(o);
        syncFaultRepairHours(savedOut);
        return savedOut;
    }
    /** 费用归集与归档：已关闭 → 已完成（人工+配件入成本台账，累计维修次数） */
    public WorkOrder complete(String orderNo) {
        WorkOrder o = getOrder(orderNo);
        WorkOrderStatus.check(o.getStatus(), WorkOrderStatus.COMPLETED);
        BigDecimal labor = BigDecimal.valueOf(o.getActualHours() == null ? 0 : o.getActualHours())
                .multiply(o.getLaborRate() == null ? BigDecimal.valueOf(80) : o.getLaborRate());
        try {
            costClient.addCost(new CostClient.CostView(o.getDroneCode(), "人工", labor, orderNo, LocalDate.now()));
            if (o.getPartsCost() != null && o.getPartsCost().compareTo(BigDecimal.ZERO) > 0) {
                costClient.addCost(new CostClient.CostView(o.getDroneCode(), "配件", o.getPartsCost(), orderNo, LocalDate.now()));
            }
            o.setNote(appendNote(o.getNote(), "费用已归集：人工 " + labor + " 元 + 配件 " + o.getPartsCost() + " 元"));
        } catch (FeignException e) {
            o.setNote(appendNote(o.getNote(), "成本服务归集失败：" + e.contentUTF8()));
        }
        try {
            archiveClient.addRepair(o.getDroneCode());
            o.setNote(appendNote(o.getNote(), "档案维修次数已累计"));
        } catch (FeignException e) {
            o.setNote(appendNote(o.getNote(), "档案服务累计失败：" + e.contentUTF8()));
        }
        o.setStatus(WorkOrderStatus.COMPLETED);
        o.setCompletedAt(LocalDate.now());
        WorkOrder saved = orderRepo.save(o);
        // 工单归档 → 关联故障自动闭环
        for (FaultRecord f : faultRepo.findByWorkOrderNo(orderNo)) {
            if (FaultStatus.canTransit(f.getStatus(), FaultStatus.CLOSED)) {
                f.setStatus(FaultStatus.CLOSED);
                f.setNote(appendNote(f.getNote(), "工单 " + orderNo + " 归档，故障自动闭环"));
                faultRepo.save(f);
            }
        }
        // 工单归档 → 关联的保养计划自动登记完成
        for (MaintenancePlan p : planRepo.findByDroneCode(o.getDroneCode())) {
            if (PlanStatus.TO_ORDER.equals(p.getStatus()) && orderNo.equals(orderNoInNote(p.getNote()))) {
                markPlanDone(p, "工单 " + orderNo + " 归档，自动登记完成");
            }
        }
        return saved;
    }

    /** 一键完成：从当前状态往前推进，但**不代替人工检验 */
    public WorkOrder closeOrder(String orderNo, double actualHours) {
        WorkOrder o = getOrder(orderNo);
        String st = o.getStatus();
        if (WorkOrderStatus.COMPLETED.equals(st)) throw new IllegalArgumentException("工单已完成，不可重复关闭");
        if (WorkOrderStatus.CANCELED.equals(st)) throw new IllegalArgumentException("已作废工单不可关闭");
        if (actualHours < 0) throw new IllegalArgumentException("实际工时不能为负");
        if (WorkOrderStatus.INSPECTING.equals(st)) {
            throw new IllegalArgumentException("工单处于「检验中」，请先登记检验结论（合格后才可出库归档）");
        }

        if (WorkOrderStatus.PENDING.equals(st) || WorkOrderStatus.PENDING_APPROVAL.equals(st)) {
            o = start(orderNo);
        }
        if (WorkOrderStatus.REPAIRING.equals(o.getStatus())) {
            o = finish(orderNo, actualHours, "");
        }
        if (WorkOrderStatus.PENDING_OUT.equals(o.getStatus())) {
            o = outbound(orderNo);
        }
        if (WorkOrderStatus.CLOSED.equals(o.getStatus())) {
            o = complete(orderNo);
        }
        return o;
    }

    /** 作废：非终态可作废（审批驳回也走作废），释放预占 */
    public WorkOrder cancelOrder(String orderNo, String reason) {
        WorkOrder o = getOrder(orderNo);
        if (!WorkOrderStatus.CANCELABLE.contains(o.getStatus())) {
            throw new IllegalArgumentException("工单状态为「" + o.getStatus() + "」，不可作废（可作废状态："
                    + WorkOrderStatus.CANCELABLE + "）");
        }
        o.setStatus(WorkOrderStatus.CANCELED);
        o.setNote(appendNote(reason == null || reason.isBlank() ? "计划变更" : reason, "作废不归集费用"));
        releaseReserve(o);
        return orderRepo.save(o);
    }


    /** 确认提醒：临期/逾期 → 已确认 */
    public MaintenancePlan confirmPlan(Long planId) {
        MaintenancePlan p = planRepo.findById(planId)
                .orElseThrow(() -> new IllegalArgumentException("无此保养计划 #" + planId));
        PlanStatus.check(p.getStatus(), PlanStatus.CONFIRMED);
        p.setStatus(PlanStatus.CONFIRMED);
        p.setNote(appendNote(p.getNote(), "提醒已确认"));
        return planRepo.save(p);
    }

    /** 延期：临期/逾期/已确认/已转工单 → 已延期（到期后重算回到临期/逾期） */
    public MaintenancePlan deferPlan(Long planId, int days) {
        if (days < 1 || days > 7) throw new IllegalArgumentException("延期天数需在 1~7 之间");
        MaintenancePlan p = planRepo.findById(planId)
                .orElseThrow(() -> new IllegalArgumentException("无此保养计划 #" + planId));
        PlanStatus.check(p.getStatus(), PlanStatus.DEFERRED);
        p.setStatus(PlanStatus.DEFERRED);
        LocalDate target = LocalDate.now().plusDays(days);
        p.setDeferredTo(target);
        // 延期期间以下次到期日 = 延期日，余量按新日期重算，提醒级别随之更新
        p.setNextDueAt(target);
        p.setRemainingDays((int) java.time.temporal.ChronoUnit.DAYS.between(LocalDate.now(), target));
        if (p.getHoursInterval() != null) {
            p.setRemainingHours(p.getHoursInterval());
        }
        p.setRemindLevel("正常");
        p.setNote(appendNote(p.getNote(), "延期至 " + target + "，余量按延期日重算"));
        return planRepo.save(p);
    }

    /** 外部写入站内信（保单/年检到期提醒，由档案服务调用） */
    public Notice createNotice(Notice n) {
        if (n.getTitle() == null || n.getTitle().isBlank()) {
            throw new IllegalArgumentException("站内信标题不能为空");
        }
        n.setId(null);
        n.setReadFlag(false);
        if (n.getCreatedAt() == null) n.setCreatedAt(LocalDate.now());
        if (n.getLevel() == null || n.getLevel().isBlank()) n.setLevel("到期提醒");
        return noticeRepo.save(n);
    }

    public List<Notice> notices(boolean onlyUnread, String role) {
        List<Notice> all = onlyUnread ? noticeRepo.findByReadFlagFalseOrderByCreatedAtDescIdDesc()
                : noticeRepo.findAllByOrderByCreatedAtDescIdDesc();
        return all.stream().filter((n) -> visibleTo(n, role)).toList();
    }

    /** 站内信是否对该角色可见：未指定接收角色=全员；ADMIN 全可见 */
    private boolean visibleTo(Notice n, String role) {
        String target = n.getTargetRole();
        if (target == null || target.isBlank()) return true;
        if (role == null || role.isBlank()) return true;
        return "ADMIN".equals(role) || target.equals(role);
    }

    /** 给指定角色发站内信（跨角色交接） */
    public Notice notifyRole(String role, String title, String content, String droneCode) {
        Notice n = new Notice();
        n.setLevel("流程通知");
        n.setTargetRole(role);
        n.setTitle(title);
        n.setContent(content);
        n.setDroneCode(droneCode);
        return createNotice(n);
    }

    public Notice readNotice(Long id) {
        Notice n = noticeRepo.findById(id)
                .orElseThrow(() -> new IllegalArgumentException("无此站内信 #" + id));
        n.setReadFlag(true);
        return noticeRepo.save(n);
    }

    public Map<String, Object> noticeSummary(String role) {
        List<Notice> all = noticeRepo.findAll().stream().filter((n) -> visibleTo(n, role)).toList();
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("unread", all.stream().filter((n) -> !Boolean.TRUE.equals(n.getReadFlag())).count());
        m.put("total", all.size());
        return m;
    }

    /** 自动补偿：扫描待处理/待审批且无预占单的工单，批量重试预占 */
    public Map<String, Object> autoRetryReserves() {
        List<WorkOrder> candidates = orderRepo.findByStatusInOrderByCreatedAtDesc(
                List.of(WorkOrderStatus.PENDING, WorkOrderStatus.PENDING_APPROVAL));
        int tried = 0, success = 0;
        for (WorkOrder o : candidates) {
            if (o.getReserveNo() != null && !o.getReserveNo().isBlank()) continue;
            if (o.getLines() == null || o.getLines().isEmpty()) continue;
            tried++;
            WorkOrder after = retryReserve(o.getOrderNo());
            if (after.getReserveNo() != null && !after.getReserveNo().isBlank()) success++;
        }
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("tried", tried);
        m.put("success", success);
        m.put("message", "自动补偿重试完成：" + success + "/" + tried);
        return m;
    }


    /** 登记故障：90 天内同设备同分类 ≥2 次自动判定为重复故障 */
    public FaultRecord addFault(FaultRecord f) {
        if (f.getDroneCode() == null || f.getDroneCode().isBlank()) {
            throw new IllegalArgumentException("设备编号不能为空");
        }
        FaultCategory.check(f.getCategory());
        requireDrone(f.getDroneCode().trim());
        if (f.getOccurredAt() == null) f.setOccurredAt(LocalDate.now());
        long cnt = faultRepo.countByDroneCodeAndCategoryAndOccurredAtBetween(
                f.getDroneCode(), f.getCategory(),
                f.getOccurredAt().minusDays(90), f.getOccurredAt());
        f.setRepeated(cnt >= 1);
        f.setStatus(FaultStatus.PENDING);
        return faultRepo.save(f);
    }

    private FaultRecord transitFault(Long id, String target, String action) {
        FaultRecord f = faultRepo.findById(id)
                .orElseThrow(() -> new IllegalArgumentException("故障记录不存在：" + id));
        FaultStatus.check(f.getStatus(), target);
        f.setStatus(target);
        f.setNote((f.getNote() == null || f.getNote().isBlank() ? "" : f.getNote() + "；") + action);
        return faultRepo.save(f);
    }


    public FaultRecord confirmFault(Long id) {
        return transitFault(id, FaultStatus.CONFIRMED, "故障已确认");
    }

    /** 工单闭环后，把实际工时回写到关联故障的修复时长（MTTR 用） */
    private void syncFaultRepairHours(WorkOrder o) {
        if (o == null || o.getActualHours() == null) return;
        java.util.List<FaultRecord> list = faultRepo.findByWorkOrderNo(o.getOrderNo());
        for (FaultRecord f : list) {
            f.setRepairHours(o.getActualHours());
            f.setNote(appendNote(f.getNote(), "修复时长按工单实际工时回写：" + o.getActualHours() + " h"));
            faultRepo.save(f);
        }
    }

    public FaultRecord linkFault(Long id, String workOrderNo) {
        if (workOrderNo == null || workOrderNo.isBlank()) {
            throw new IllegalArgumentException("工单号不能为空");
        }
        FaultRecord f = faultRepo.findById(id)
                .orElseThrow(() -> new IllegalArgumentException("故障记录不存在：" + id));
        WorkOrder o = getOrder(workOrderNo.trim());
        if (WorkOrderStatus.CANCELED.equals(o.getStatus())) {
            throw new IllegalArgumentException("工单 " + workOrderNo + " 已作废，不能关联故障");
        }
        if (!f.getDroneCode().equals(o.getDroneCode())) {
            throw new IllegalArgumentException("工单 " + workOrderNo + " 的设备（" + o.getDroneCode()
                    + "）与故障设备（" + f.getDroneCode() + "）不一致");
        }
        FaultRecord saved = transitFault(id, FaultStatus.LINKED, "已关联工单 " + workOrderNo + "（工单归档后自动闭环）");
        saved.setWorkOrderNo(workOrderNo.trim());
        // 修复时长只认工单实际工时：已闭环立即回写，未闭环先清空
        if (WorkOrderStatus.CLOSED.equals(o.getStatus()) || WorkOrderStatus.COMPLETED.equals(o.getStatus())) {
            saved.setRepairHours(o.getActualHours());
            saved.setNote(appendNote(saved.getNote(), "修复时长取自工单实际工时：" + o.getActualHours() + " h"));
        } else {
            saved.setRepairHours(null);
            saved.setNote(appendNote(saved.getNote(), "修复时长待工单闭环后按实际工时回写"));
        }
        return faultRepo.save(saved);
    }

    public FaultRecord closeFault(Long id) {
        return transitFault(id, FaultStatus.CLOSED, "故障已闭环");
    }

    public FaultRecord ignoreFault(Long id, String reason) {
        return transitFault(id, FaultStatus.IGNORED,
                "已忽略：" + (reason == null || reason.isBlank() ? "非故障" : reason));
    }

    public List<FaultRecord> listFaults(String droneCode) {
        if (droneCode != null && !droneCode.isBlank()) {
            return faultRepo.findByDroneCodeOrderByOccurredAtDesc(droneCode.trim());
        }
        return faultRepo.findAll().stream()
                .sorted(java.util.Comparator.comparing(FaultRecord::getOccurredAt).reversed())
                .toList();
    }

    /** 可靠性指标：MTBF / MTTR / 故障率 / 重复率 */
    public Map<String, Object> faultStats(String from, String to) {
        LocalDate f = LocalDate.parse(from), t = LocalDate.parse(to);
        List<FaultRecord> fs = faultRepo.findByOccurredAtBetweenOrderByOccurredAtDesc(f, t);
        long total = fs.size();
        long repeated = fs.stream().filter(x -> Boolean.TRUE.equals(x.getRepeated())).count();
        double mttr = fs.stream().filter(x -> x.getRepairHours() != null)
                .mapToDouble(FaultRecord::getRepairHours).average().orElse(0);
        double hours = archiveClient.drones().stream()
                .mapToDouble(d -> d.totalHours() == null ? 0 : d.totalHours()).sum();
        int fleet = Math.max(1, archiveClient.drones().size());
        double mtbf = total > 0 ? hours / total : 0;
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("period", from + " ~ " + to);
        m.put("faultCount", total);
        m.put("repeatedFaultCount", repeated);
        m.put("repeatRate", total > 0 ? Math.round(repeated * 1000.0 / total) / 10.0 : 0);
        m.put("fleetHours", Math.round(hours * 10) / 10.0);
        m.put("mtbf", Math.round(mtbf * 10) / 10.0);
        m.put("mttr", Math.round(mttr * 10) / 10.0);
        m.put("faultRate", total > 0 ? Math.round(total * 1000.0 / Math.max(1, fleet)) / 10.0 : 0);
        return m;
    }

    /** 补偿重试：预占失败/缺件的工单重新预占（失败原因写回 note） */
    public WorkOrder retryReserve(String orderNo) {
        WorkOrder o = getOrder(orderNo);
        if (o.getReserveNo() != null && !o.getReserveNo().isBlank()) {
            throw new IllegalArgumentException("该工单已有预占单：" + o.getReserveNo());
        }
        if (!WorkOrderStatus.CANCELABLE.contains(o.getStatus())) {
            throw new IllegalArgumentException("工单状态为「" + o.getStatus() + "」，不可重试预占");
        }
        if (o.getLines() == null || o.getLines().isEmpty()) {
            throw new IllegalArgumentException("工单无配件需求，无需预占");
        }
        try {
            InventoryClient.ReserveRequest req = new InventoryClient.ReserveRequest(
                    o.getOrderNo(),
                    o.getLines().stream().map(l -> new InventoryClient.Line(l.getPartNo(), l.getQty())).toList());
            InventoryClient.ReserveResult r = inventoryClient.reserve(req);
            if (r.ok()) {
                o.setReserveNo(r.reserveNo());
                o.setNote(appendNote(o.getNote(), "补偿重试成功，已预占：" + r.reserveNo()));
            } else {
                o.setNote(appendNote(o.getNote(), "补偿重试仍缺件：" + String.join("；", r.shortages())));
            }
        } catch (FeignException e) {
            o.setNote(appendNote(o.getNote(), "补偿重试失败：" + e.contentUTF8()));
        }
        return orderRepo.save(o);
    }

    /** 补偿重试：已关闭但配件费为 0 的工单重新出库 */
    public WorkOrder retryOutbound(String orderNo) {
        WorkOrder o = getOrder(orderNo);
        if (!WorkOrderStatus.CLOSED.equals(o.getStatus()) && !WorkOrderStatus.COMPLETED.equals(o.getStatus())) {
            throw new IllegalArgumentException("仅已关闭/已完成的工单可重试出库");
        }
        if (o.getReserveNo() == null || o.getReserveNo().isBlank()) {
            throw new IllegalArgumentException("该工单无预占单，无法重试出库");
        }
        if (o.getPartsCost() != null && o.getPartsCost().compareTo(BigDecimal.ZERO) > 0) {
            throw new IllegalArgumentException("配件费已回填，无需重试出库");
        }
        try {
            InventoryClient.ReserveResult r = inventoryClient.dispatch(orderNo);
            if (r.ok()) {
                o.setPartsCost(r.amount() == null ? BigDecimal.ZERO : r.amount());
                o.setNote(appendNote(o.getNote(), "补偿重试出库成功，金额 " + o.getPartsCost()));
            } else {
                o.setNote(appendNote(o.getNote(), "补偿重试出库失败：" + r.shortages()));
            }
        } catch (FeignException e) {
            o.setNote(appendNote(o.getNote(), "补偿重试出库异常：" + e.contentUTF8()));
        }
        return orderRepo.save(o);
    }

    private void releaseReserve(WorkOrder o) {
        if (o.getReserveNo() != null && !o.getReserveNo().isBlank()) {
            try {
                inventoryClient.release(o.getOrderNo());
                o.setNote(appendNote(o.getNote(), "预占库存已释放"));
            } catch (FeignException e) {
                o.setNote(appendNote(o.getNote(), "库存释放失败：" + e.contentUTF8()));
            }
        }
    }

    private String appendNote(String note, String add) {
        return (note == null || note.isBlank()) ? add : note + "；" + add;
    }


    public Map<String, Object> requirements(String orderNo) {
        WorkOrder o = getOrder(orderNo);
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("orderNo", o.getOrderNo());
        m.put("droneCode", o.getDroneCode());
        m.put("type", o.getType());
        m.put("status", o.getStatus());
        m.put("lines", o.getLines());
        return m;
    }

    public boolean hasOpen(String droneCode) {
        return !orderRepo.findByDroneCodeAndStatusIn(droneCode, WorkOrderStatus.OPEN).isEmpty();
    }

    public Map<String, Object> metrics(String from, String to) {
        List<WorkOrder> closed = orderRepo.findByStatusInAndCloseAtBetweenOrderByCloseAtDesc(
                WorkOrderStatus.COST_SETTLED, LocalDate.parse(from), LocalDate.parse(to));
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("planCount", planRepo.count());
        m.put("overduePlans", planRepo.countByRemindLevel("逾期"));
        m.put("nearPlans", planRepo.countByRemindLevel("临期"));
        m.put("orderTotal", orderRepo.count());
        m.put("pendingOrders", orderRepo.countByStatus(WorkOrderStatus.PENDING));
        m.put("approvalOrders", orderRepo.countByStatus(WorkOrderStatus.PENDING_APPROVAL));
        m.put("repairingOrders", orderRepo.countByStatus(WorkOrderStatus.REPAIRING));
        m.put("inspectingOrders", orderRepo.countByStatus(WorkOrderStatus.INSPECTING));
        m.put("outboundOrders", orderRepo.countByStatus(WorkOrderStatus.PENDING_OUT));
        m.put("closedOrders", closed.size());
        m.put("completedOrders", orderRepo.countByStatus(WorkOrderStatus.COMPLETED));
        return m;
    }
}
