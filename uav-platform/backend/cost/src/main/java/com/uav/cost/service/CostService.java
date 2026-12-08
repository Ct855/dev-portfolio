package com.uav.cost.service;

import com.uav.cost.bean.CostRecord;
import com.uav.cost.bean.CostStatus;
import com.uav.cost.bean.FleetAssessment;
import com.uav.cost.dao.CostRecordRepository;
import com.uav.cost.dao.FleetAssessmentRepository;
import com.uav.cost.remote.ArchiveClient;
import com.uav.cost.remote.BatteryClient;
import com.uav.cost.remote.MaintenanceClient;
import feign.FeignException;
import org.springframework.stereotype.Service;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

@Service
public class CostService {

    private final CostRecordRepository costRepo;
    private final FleetAssessmentRepository assessmentRepo;
    private final MaintenanceClient maintenanceClient;
    private final ArchiveClient archiveClient;
    private final BatteryClient batteryClient;

    public CostService(CostRecordRepository costRepo, FleetAssessmentRepository assessmentRepo,
                       MaintenanceClient maintenanceClient, ArchiveClient archiveClient,
                       BatteryClient batteryClient) {
        this.costRepo = costRepo;
        this.assessmentRepo = assessmentRepo;
        this.maintenanceClient = maintenanceClient;
        this.archiveClient = archiveClient;
        this.batteryClient = batteryClient;
    }


    public List<CostRecord> listCosts(String from, String to, String droneCode) {
        List<CostRecord> all = costRepo.findAllByOrderByOccurredAtDesc();
        LocalDate f = (from == null || from.isBlank()) ? null : LocalDate.parse(from);
        LocalDate t = (to == null || to.isBlank()) ? null : LocalDate.parse(to);
        return all.stream().filter(c ->
                (f == null || !c.getOccurredAt().isBefore(f))
                        && (t == null || !c.getOccurredAt().isAfter(t))
                        && (droneCode == null || droneCode.isBlank() || droneCode.equals(c.getDroneCode()))
        ).toList();
    }

    /** 远程接口：维保服务关闭工单后回写费用 */
    public CostRecord addCost(CostRecord c) {
        if (c.getDroneCode() == null || c.getDroneCode().isBlank()) {
            throw new IllegalArgumentException("设备编号不能为空");
        }
        if (c.getAmount() == null || c.getAmount().compareTo(BigDecimal.ZERO) <= 0) {
            throw new IllegalArgumentException("金额必须大于 0");
        }
        c.setId(null);
        if (c.getOccurredAt() == null) c.setOccurredAt(LocalDate.now());
        return costRepo.save(c);
    }

    /** 费用归集（三路远程协作）：① 远程取已关闭工单 */
    public Map<String, Object> aggregate(String from, String to) {
        LocalDate f = LocalDate.parse(from), t = LocalDate.parse(to);
        List<MaintenanceClient.OrderView> orders;
        Map<String, Object> ind;
        try {
            // 跨服务①：维保服务——已关闭工单
            orders = maintenanceClient.orders("已关闭,已完成", from, to);
        } catch (FeignException e) {
            throw new IllegalArgumentException("维保服务不可用：" + e.contentUTF8());
        }
        try {
            // 跨服务②：档案服务——保养与故障指标
            ind = archiveClient.indicators(from, to);
        } catch (FeignException e) {
            throw new IllegalArgumentException("档案服务不可用：" + e.contentUTF8());
        }

        BigDecimal laborTotal = BigDecimal.ZERO;
        BigDecimal partsTotal = BigDecimal.ZERO;
        LocalDate today = LocalDate.now();
        for (MaintenanceClient.OrderView o : orders) {
            double ah = o.actualHours() == null ? 0 : o.actualHours();
            BigDecimal rate = o.laborRate() == null ? BigDecimal.ZERO : o.laborRate();
            BigDecimal labor = BigDecimal.valueOf(ah).multiply(rate);
            if (labor.compareTo(BigDecimal.ZERO) > 0) {
                java.time.LocalDate at = o.closeAt() == null ? today : o.closeAt();
                if (!costRepo.existsBySourceOrderAndTypeAndDroneCode(o.orderNo(), "人工", o.droneCode())) costRepo.save(costRecord(o.droneCode(), "人工", labor, at, o.orderNo()));
                laborTotal = laborTotal.add(labor);
            }
            BigDecimal parts = o.partsCost() == null ? BigDecimal.ZERO : o.partsCost();
            if (parts.compareTo(BigDecimal.ZERO) > 0) {
                java.time.LocalDate at2 = o.closeAt() == null ? today : o.closeAt();
                if (!costRepo.existsBySourceOrderAndTypeAndDroneCode(o.orderNo(), "配件", o.droneCode())) costRepo.save(costRecord(o.droneCode(), "配件", parts, at2, o.orderNo()));
                partsTotal = partsTotal.add(parts);
            }
        }

        // 归集产生的台账记录状态：已归集
        // （新增记录默认即 已归集，可在报表中调整/锁定）

        BigDecimal purchase = toBigDecimal(ind.get("totalPurchase"));
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("statisticPeriod", from + " ~ " + to);
        m.put("closedOrders", orders.size());
        m.put("laborCost", laborTotal);
        m.put("partsCost", partsTotal);
        // 全寿命成本 = 购置 + 人工 + 配件 + 电池 + 外委 + 保险 + 年检
        // 跨服务③：档案服务——保险 / 年检费用写入台账（按来源单号幂等）
        try {
            for (Map<String, Object> item : archiveClient.costItems(from, to)) {
                String drone = String.valueOf(item.get("droneCode"));
                String type = String.valueOf(item.get("type"));
                BigDecimal amt = toBigDecimal(item.get("amount"));
                String src = String.valueOf(item.get("source"));
                if (amt.compareTo(BigDecimal.ZERO) <= 0) continue;
                if (!costRepo.existsBySourceOrderAndTypeAndDroneCode(src, type, drone)) {
                    java.time.LocalDate at = today;
                    Object od = item.get("occurredAt");
                    if (od != null) {
                        try {
                            at = java.time.LocalDate.parse(String.valueOf(od));
                        } catch (RuntimeException ignore) {
                            // 日期异常时退回当天
                        }
                    }
                    CostRecord c = costRecord(drone, type, amt, at, src);
                    costRepo.save(c);
                }
            }
        } catch (FeignException e) {
            throw new IllegalArgumentException("档案服务费用取数失败：" + e.contentUTF8());
        }

        BigDecimal insurance = BigDecimal.ZERO, inspection = BigDecimal.ZERO;
        BigDecimal battery = BigDecimal.ZERO, outsource = BigDecimal.ZERO;
        for (CostRecord c : costRepo.findAllByOrderByOccurredAtDesc()) {
            if (c.getAmount() == null) continue;
            // 区间外的台账不计入本次汇总
            if (c.getOccurredAt() != null && (c.getOccurredAt().isBefore(f) || c.getOccurredAt().isAfter(t))) continue;
            if ("保险".equals(c.getType())) insurance = insurance.add(c.getAmount());
            else if ("年检".equals(c.getType())) inspection = inspection.add(c.getAmount());
            else if ("电池".equals(c.getType()) || "电池更换".equals(c.getType())) battery = battery.add(c.getAmount());
            else if ("外委".equals(c.getType())) outsource = outsource.add(c.getAmount());
        }
        m.put("insuranceCost", insurance);
        m.put("inspectionCost", inspection);
        m.put("batteryCost", battery);
        m.put("outsourceCost", outsource);
        m.put("fleetLifecycleCost", purchase.add(laborTotal).add(partsTotal)
                .add(battery).add(outsource).add(insurance).add(inspection));
        m.put("totalPurchase", purchase);
        m.put("droneCount", ind.getOrDefault("droneCount", 0));
        m.put("faultCount", ind.getOrDefault("faultCount", 0));
        m.put("message", "费用已归集入台账（人工=实际工时×单价，配件=出库金额，保险=保费，年检=年检费用；均按发生日期归入区间）");
        return m;
    }


    /** 机队健康度评估（三路远程指标）：评分 = 档案 20% + 保养 30% + 故障 25% + */
    public FleetAssessment fleetAssess(String from, String to) {
        Map<String, Object> ind, met;
        List<BatteryClient.BatteryView> bats;
        try {
            // 跨服务①：档案指标 ②：维保指标 ③：电池健康
            ind = archiveClient.indicators(from, to);
            met = maintenanceClient.metrics(from, to);
            bats = batteryClient.batteries();
        } catch (FeignException e) {
            throw new IllegalArgumentException("远程指标获取失败：" + e.contentUTF8());
        }

        int drones = toInt(ind.get("droneCount"), 0);
        int faults = toInt(ind.get("faultCount"), 0);
        int repeated = toInt(ind.get("repeatedFaultCount"), 0);
        int plans = toInt(met.get("planCount"), 0);
        int overdue = toInt(met.get("overduePlans"), 0);
        List<BatteryClient.BatteryView> assessed = bats.stream().filter(b -> b.soh() != null).toList();
        double avgSoh = assessed.isEmpty() ? 100.0
                : assessed.stream().mapToDouble(BatteryClient.BatteryView::soh).average().orElse(100.0);

        // 四项加权
        double completeness = toDouble(ind.get("archiveCompleteness"), 100.0);
        double archiveScore = 20 * Math.max(0, Math.min(1.0, completeness / 100.0));
        double maintScore = 30 * (1 - Math.min(1.0, (double) overdue / Math.max(1, plans)));
        double faultScore = 25 * (1 - Math.min(1.0, (double) repeated / Math.max(1, faults)));
        double batteryScore = 25 * avgSoh / 100.0;
        double score = Math.round((archiveScore + maintScore + faultScore + batteryScore) * 10) / 10.0;
        String grade = score >= 90 ? "优" : score >= 80 ? "良" : score >= 65 ? "关注" : "差";

        FleetAssessment fa = new FleetAssessment();
        fa.setAssessedAt(LocalDate.now());
        fa.setPeriod(from + " ~ " + to);
        fa.setScore(score);
        fa.setGrade(grade);
        fa.setDetail(String.format(
                "档案完整度20%%=%.1f（完整度%.1f%%） 保养30%%=%.1f 故障25%%=%.1f 电池25%%=%.1f"
                        + "（机队%d架 / 故障%d次（重复%d）/ 计划%d条（逾期%d）/ 已评估电池%d块，平均SOH %.1f%%）",
                archiveScore, completeness, maintScore, faultScore, batteryScore,
                drones, faults, repeated, plans, overdue, assessed.size(), avgSoh));
        fa.setModelVersion("v1.0-四维加权(档案20/保养30/故障25/电池25)");
        // ，不跳态）
        fa.setStatus("已评分");
        FleetAssessment scored = assessmentRepo.save(fa);
        if (CostStatus.ASSESS.getOrDefault(scored.getStatus(), java.util.Set.of()).contains("已生成建议")) {
            scored.setStatus("已生成建议");
            scored = assessmentRepo.save(scored);
        }
        return scored;
    }


    /** 费用调整：已归集 → 待调整 */
    public CostRecord adjust(Long id, String note) {
        CostRecord c = costRepo.findById(id)
                .orElseThrow(() -> new IllegalArgumentException("无此费用记录 #" + id));
        CostStatus.checkLedger(c.getStatus(), "待调整");
        c.setStatus("待调整");
        c.setNote(note == null || note.isBlank() ? "金额调整" : note);
        return costRepo.save(c);
    }

    /** 调整确认：待调整 → 已调整 */
    public CostRecord confirmAdjust(Long id) {
        CostRecord c = costRepo.findById(id)
                .orElseThrow(() -> new IllegalArgumentException("无此费用记录 #" + id));
        CostStatus.checkLedger(c.getStatus(), "已调整");
        c.setStatus("已调整");
        c.setNote("调整已确认");
        return costRepo.save(c);
    }

    /** 锁定：已归集/已调整 → 已锁定（锁定后不可再调整） */
    /** 回滚迁移：已调整 → 已归集（重新归集） */
    public CostRecord reopenLedger(Long id, String reason) {
        CostRecord c = costRepo.findById(id)
                .orElseThrow(() -> new IllegalArgumentException("无此台账记录 #" + id));
        com.uav.cost.bean.CostStatus.checkLedger(c.getStatus(), "已归集");
        c.setStatus("已归集");
        c.setNote((c.getNote() == null || c.getNote().isBlank() ? "" : c.getNote() + "；")
                + "重新归集：" + (reason == null || reason.isBlank() ? "复核后重算" : reason));
        return costRepo.save(c);
    }

    public CostRecord lock(Long id) {
        CostRecord c = costRepo.findById(id)
                .orElseThrow(() -> new IllegalArgumentException("无此费用记录 #" + id));
        CostStatus.checkLedger(c.getStatus(), "已锁定");
        c.setStatus("已锁定");
        c.setNote("已锁定（关账）");
        return costRepo.save(c);
    }

    /** 评估导出：已评分/已生成建议 → 已导出，并生成报表文件内容 */
    public FleetAssessment exportAssessment(Long id) {
        FleetAssessment fa = assessmentRepo.findById(id)
                .orElseThrow(() -> new IllegalArgumentException("无此评估记录 #" + id));
        CostStatus.checkAssess(fa.getStatus(), "已导出");
        String csv = healthReportCsv(fa);
        String fileName = reportFileName(fa);
        fa.setExportLog(fileName + "（" + csv.getBytes(java.nio.charset.StandardCharsets.UTF_8).length + " 字节，"
                + (csv.split("\n").length - 1) + " 行）");
        fa.setStatus("已导出");
        return assessmentRepo.save(fa);
    }

    /** 报表内容（CSV，Excel 可直接打开） */
    public String healthReportCsv(Long id) {
        FleetAssessment fa = assessmentRepo.findById(id)
                .orElseThrow(() -> new IllegalArgumentException("无此评估记录 #" + id));
        return healthReportCsv(fa);
    }

    private String healthReportCsv(FleetAssessment fa) {
        StringBuilder sb = new StringBuilder();
        sb.append("统计区间,评估日期,得分,等级,模型版本,明细\n");
        sb.append(fa.getPeriod()).append(',').append(fa.getAssessedAt()).append(',')
          .append(fa.getScore()).append(',').append(fa.getGrade()).append(',')
          .append(fa.getModelVersion()).append(',')
          .append(String.valueOf(fa.getDetail()).replace(",", "；")).append('\n');
        return sb.toString();
    }

    public String reportFileName(Long id) {
        FleetAssessment fa = assessmentRepo.findById(id)
                .orElseThrow(() -> new IllegalArgumentException("无此评估记录 #" + id));
        return reportFileName(fa);
    }

    private String reportFileName(FleetAssessment fa) {
        return "fleet-health-" + fa.getId() + "-" + fa.getAssessedAt() + ".csv";
    }

    public List<FleetAssessment> listAssessments() {
        return assessmentRepo.findAllByOrderByAssessedAtDesc();
    }

    /** 趋势分析：近 N 个月按月汇总人工/配件/合计（内存计算，不建表） */
    public java.util.List<Map<String, Object>> trend(int months) {
        int n = Math.max(1, Math.min(24, months));
        LocalDate start = LocalDate.now().withDayOfMonth(1).minusMonths(n - 1L);
        java.util.TreeMap<String, Map<String, Object>> bucket = new java.util.TreeMap<>();
        for (int i = 0; i < n; i++) {
            String key = start.plusMonths(i).toString().substring(0, 7);
            Map<String, Object> row = new java.util.LinkedHashMap<>();
            row.put("month", key);
            row.put("labor", java.math.BigDecimal.ZERO);
            row.put("parts", java.math.BigDecimal.ZERO);
            row.put("total", java.math.BigDecimal.ZERO);
            bucket.put(key, row);
        }
        for (CostRecord c : costRepo.findAllByOrderByOccurredAtDesc()) {
            if (c.getOccurredAt() == null || c.getOccurredAt().isBefore(start)) continue;
            String key = c.getOccurredAt().toString().substring(0, 7);
            Map<String, Object> row = bucket.get(key);
            if (row == null) continue;
            java.math.BigDecimal amt = c.getAmount() == null ? java.math.BigDecimal.ZERO : c.getAmount();
            String field = "人工".equals(c.getType()) ? "labor" : "parts";
            row.put(field, ((java.math.BigDecimal) row.get(field)).add(amt));
            row.put("total", ((java.math.BigDecimal) row.get("total")).add(amt));
        }
        return new java.util.ArrayList<>(bucket.values());
    }


    public String csv() {
        StringBuilder sb = new StringBuilder("\uFEFF无人机编号,费用类型,金额,发生日期,来源单据\n");
        for (CostRecord c : costRepo.findAllByOrderByOccurredAtDesc()) {
            sb.append(nvl(c.getDroneCode())).append(',')
                    .append(nvl(c.getType())).append(',')
                    .append(c.getAmount()).append(',')
                    .append(c.getOccurredAt()).append(',')
                    .append(nvl(c.getSourceOrder())).append('\n');
        }
        return sb.toString();
    }


    private CostRecord costRecord(String droneCode, String type, BigDecimal amount, LocalDate date, String sourceOrder) {
        CostRecord c = new CostRecord();
        c.setDroneCode(droneCode);
        c.setType(type);
        c.setAmount(amount);
        c.setOccurredAt(date);
        c.setSourceOrder(sourceOrder);
        c.setStatus("已归集");
        return c;
    }

    private String nvl(Object o) {
        return o == null ? "" : String.valueOf(o);
    }

    private double toDouble(Object v, double def) {
        if (v == null) return def;
        try { return Double.parseDouble(String.valueOf(v)); } catch (RuntimeException e) { return def; }
    }

    private int toInt(Object v, int def) {
        if (v == null) return def;
        if (v instanceof Number n) return n.intValue();
        try { return Integer.parseInt(v.toString()); } catch (Exception e) { return def; }
    }

    private BigDecimal toBigDecimal(Object v) {
        if (v == null) return BigDecimal.ZERO;
        if (v instanceof BigDecimal bd) return bd;
        if (v instanceof Number n) return BigDecimal.valueOf(n.doubleValue());
        try { return new BigDecimal(v.toString()); } catch (Exception e) { return BigDecimal.ZERO; }
    }
}
