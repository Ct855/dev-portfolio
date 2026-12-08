package com.uav.archive.service;

import com.uav.archive.bean.Drone;
import com.uav.archive.bean.InspectionRecord;
import com.uav.archive.bean.Policy;
import com.uav.archive.bean.PolicyStatus;
import com.uav.archive.bean.PolicyRenewal;
import com.uav.archive.dao.DroneRepository;
import com.uav.archive.dao.InspectionRepository;
import com.uav.archive.dao.PolicyRepository;
import com.uav.archive.dao.PolicyRenewalRepository;
import com.uav.archive.remote.MaintenanceClient;
import feign.FeignException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

@Service
public class ArchiveService {

    private final DroneRepository droneRepo;
    private final PolicyRepository policyRepo;
    private final PolicyRenewalRepository renewalRepo;
    private final InspectionRepository inspectionRepo;
    private final MaintenanceClient maintenanceClient;

    public ArchiveService(DroneRepository droneRepo,
                          PolicyRepository policyRepo, PolicyRenewalRepository renewalRepo, InspectionRepository inspectionRepo,
                          MaintenanceClient maintenanceClient) {
        this.droneRepo = droneRepo;
        this.policyRepo = policyRepo;
        this.renewalRepo = renewalRepo;
        this.inspectionRepo = inspectionRepo;
        this.maintenanceClient = maintenanceClient;
    }


    public List<Drone> listDrones(String keyword, String status) {
        List<Drone> list = (keyword != null && !keyword.isBlank())
                ? droneRepo.findByCodeContainingOrderByCode(keyword.trim())
                : droneRepo.findAllByOrderByCode();
        if (status != null && !status.isBlank()) {
            list = list.stream().filter(d -> status.equals(d.getStatus())).toList();
        }
        return list;
    }

    public Drone getDrone(String code) {
        return droneRepo.findByCode(code)
                .orElseThrow(() -> new IllegalArgumentException("无此设备：" + code));
    }

    /** 分页查询 */
    public Map<String, Object> pageDrones(String keyword, String status, int page, int size) {
        List<Drone> all = listDrones(keyword, status);
        int safeSize = Math.max(1, Math.min(200, size));
        int safePage = Math.max(0, page);
        int from = Math.min(all.size(), safePage * safeSize);
        int to = Math.min(all.size(), from + safeSize);
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("content", all.subList(from, to));
        m.put("total", all.size());
        m.put("page", safePage);
        m.put("size", safeSize);
        m.put("totalPages", (all.size() + safeSize - 1) / safeSize);
        return m;
    }

    public Drone addDrone(Drone d) {
        if (d.getCode() == null || d.getCode().isBlank()) {
            throw new IllegalArgumentException("设备编号不能为空");
        }
        if (droneRepo.existsByCode(d.getCode())) {
            throw new IllegalArgumentException("设备编号已存在：" + d.getCode());
        }
        d.setId(null);
        // 部件待补录时先置“建档中”，齐全或提交启用后转“在用”
        boolean partsReady = partsComplete(d.getPartsJson());
        d.setStatus(partsReady ? "在用" : "建档中");
        if (!partsReady) {
            d.setNote("部件待补录：请补齐机架/动力/飞控/载荷");
        }
        d.setTotalHours(0.0);
        d.setTotalSorties(0);
        d.setRepairCount(0);
        if (d.getPurchasePrice() == null) d.setPurchasePrice(BigDecimal.ZERO);
        return droneRepo.save(d);
    }

    /** 部件待补录清单：仍处于建档中、或部件 JSON 为空/不全的设备 */
    public List<Drone> pendingParts() {
        return droneRepo.findAll().stream()
                .filter(d -> "建档中".equals(d.getStatus()))
                .toList();
    }

    /** 提交建档：建档中 → 在用（四类部件须齐全） */
    public Drone activate(String code) {
        Drone d = getDrone(code);
        if (!"建档中".equals(d.getStatus())) {
            throw new IllegalArgumentException("设备状态为「" + d.getStatus() + "」，仅建档中可提交启用");
        }
        if (!partsComplete(d.getPartsJson())) {
            throw new IllegalArgumentException("四类部件档案未填齐，请先补录机架 / 动力 / 飞控 / 载荷的编号后再提交启用");
        }
        d.setStatus("在用");
        d.setNote("提交启用");
        logStatus(d, "建档中", "在用", "提交启用");
        return droneRepo.save(d);
    }

    /** 电池信息回写：装机电池编号与 SOH 快照 */
    public Drone updateBattery(String code, String batteryNo, Double soh) {
        Drone d = getDrone(code);
        if (batteryNo != null && !batteryNo.isBlank()) {
            d.setBatteryNo(batteryNo.trim());
        }
        if (soh != null) {
            d.setBatterySoh(soh);
        }
        return droneRepo.save(d);
    }

    /** 四类部件登记：编号 / 序列号 / 出厂日期 / 固件版本 */
    public Drone registerParts(String code, java.util.Map<String, String> parts) {
        Drone d = getDrone(code);
        if (parts == null || parts.isEmpty()) {
            throw new IllegalArgumentException("部件信息不能为空");
        }
        StringBuilder sb = new StringBuilder("{");
        String[] keys = {"frame", "power", "flightCtrl", "payload"};
        String[] labels = {"机架", "动力", "飞控", "载荷"};
        boolean first = true;
        for (int i = 0; i < keys.length; i++) {
            String k = keys[i];
            String no = parts.getOrDefault(k, "").trim();
            String sn = parts.getOrDefault(k + "Sn", "").trim();
            String made = parts.getOrDefault(k + "Made", "").trim();
            String fw = parts.getOrDefault(k + "Fw", "").trim();
            if (no.isEmpty() && sn.isEmpty() && made.isEmpty() && fw.isEmpty()) continue;
            if (!first) sb.append(',');
            first = false;
            sb.append('"').append(labels[i]).append("\":{")
              .append("\"编号\":\"").append(no.replace("\"", ""))
              .append("\",\"序列号\":\"").append(sn.replace("\"", ""))
              .append("\",\"出厂日期\":\"").append(made.replace("\"", ""))
              .append("\",\"固件版本\":\"").append(fw.replace("\"", ""))
              .append("\"}");
        }
        sb.append('}');
        d.setPartsJson(sb.toString());

        boolean complete = parts.getOrDefault("frame", "").trim().length() > 0
                && parts.getOrDefault("power", "").trim().length() > 0
                && parts.getOrDefault("flightCtrl", "").trim().length() > 0
                && parts.getOrDefault("payload", "").trim().length() > 0;
        if (complete && "建档中".equals(d.getStatus())) {
            logStatus(d, "建档中", "在用", "四类部件齐全自动启用");
            d.setStatus("在用");
            d.setNote("四类部件齐全，建档完成转在用");
        } else if (!complete) {
            d.setNote("部件待补录：请补齐机架/动力/飞控/载荷");
        }
        return droneRepo.save(d);
    }

    /** 变更设备状态：状态机校验（报废不可逆） */
    public Drone changeStatus(String code, String target) {
        Drone d = getDrone(code);
        if (target == null || !com.uav.archive.bean.DroneStatus.ALL.contains(target)) {
            throw new IllegalArgumentException("非法状态：" + target
                    + "，合法值：" + com.uav.archive.bean.DroneStatus.ALL);
        }
        com.uav.archive.bean.DroneStatus.check(d.getStatus(), target);
        if ("报废".equals(target)) {
            try {
                Boolean open = maintenanceClient.hasOpenOrder(code);
                if (Boolean.TRUE.equals(open)) {
                    throw new IllegalArgumentException("该设备存在未闭环工单，不能报废");
                }
            } catch (FeignException e) {
                throw new IllegalArgumentException("维保服务暂不可用（跨服务校验失败）：" + e.contentUTF8());
            }
        }
        String from = d.getStatus();
        d.setStatus(target);
        logStatus(d, from, target, "手工变更");
        return droneRepo.save(d);
    }

    /** 远程接口：飞行数据服务审核后原子累计 */
    @Transactional
    public Drone updateAccumulation(String code, Double hours, Integer sorties) {
        Drone d = getDrone(code);
        if (hours != null) d.setTotalHours((d.getTotalHours() == null ? 0 : d.getTotalHours()) + hours);
        if (sorties != null) d.setTotalSorties((d.getTotalSorties() == null ? 0 : d.getTotalSorties()) + sorties);
        return droneRepo.save(d);
    }

    /** 远程接口：维保服务关闭工单后累计维修次数 */
    @Transactional
    public Drone addRepair(String code) {
        Drone d = getDrone(code);
        d.setRepairCount(d.getRepairCount() == null ? 1 : d.getRepairCount() + 1);
        d.setLastRepairDate(LocalDate.now());
        return droneRepo.save(d);
    }

    /** 回滚：撤销已累计的飞行时长/架次（管理员授权，结果不小于 0） */
    public Drone rollbackAccumulation(String code, double hours, int sorties) {
        Drone d = getDrone(code);
        double leftHours = (d.getTotalHours() == null ? 0 : d.getTotalHours()) - hours;
        int leftSorties = (d.getTotalSorties() == null ? 0 : d.getTotalSorties()) - sorties;
        d.setTotalHours(Math.max(0, Math.round(leftHours * 10) / 10.0));
        d.setTotalSorties(Math.max(0, leftSorties));
        d.setNote("飞行记录回滚：-" + hours + "h / -" + sorties + " 架次");
        return droneRepo.save(d);
    }


    /** 部件 JSON 是否四类齐全（机架/动力/飞控/载荷） */
    private static boolean partsComplete(String partsJson) {
        if (partsJson == null || partsJson.isBlank()) return false;
        for (String label : new String[]{"机架", "动力", "飞控", "载荷"}) {
            if (!partsJson.contains("\"" + label + "\"")) return false;
        }
        return true;
    }

    /** 追加一条状态变更留痕（保留最近 8 条） */
    private void logStatus(Drone d, String from, String to, String reason) {
        String line = java.time.LocalDateTime.now().withNano(0).toString().replace('T', ' ')
                + " " + from + "→" + to
                + (reason == null || reason.isBlank() ? "" : "（" + reason + "）");
        String old = d.getStatusLog();
        String merged = (old == null || old.isBlank()) ? line : old + "\n" + line;
        String[] lines = merged.split("\n");
        if (lines.length > 8) {
            merged = String.join("\n", java.util.Arrays.copyOfRange(lines, lines.length - 8, lines.length));
        }
        d.setStatusLog(merged);
    }


    public static List<String> droneCodes(String droneCode) {
        if (droneCode == null || droneCode.isBlank()) return List.of();
        return java.util.Arrays.stream(droneCode.split("[,，;；]"))
                .map(String::trim).filter(x -> !x.isEmpty()).distinct().toList();
    }

    public Policy addPolicy(Policy p) {
        if (p.getEndDate() == null) throw new IllegalArgumentException("到期日期不能为空");
        p.setId(null);
        // 按到期日计算状态
        LocalDate today = LocalDate.now();
        if (p.getStatus() == null || p.getStatus().isBlank()) {
            if (p.getStartDate() != null && p.getStartDate().isAfter(today)) {
                p.setStatus("待生效");
            } else {
                p.setStatus(computePolicyStatus(p.getEndDate()));
            }
        }
        return policyRepo.save(p);
    }

    public List<Policy> listPolicies() {
        List<Policy> list = policyRepo.findAllByOrderByEndDate();
        for (Policy p : list) {
            if ("待生效".equals(p.getStatus()) && p.getStartDate() != null
                    && !p.getStartDate().isAfter(LocalDate.now())) {
                p.setStatus(computePolicyStatus(p.getEndDate()));
                policyRepo.save(p);
            } else if ("续保中".equals(p.getStatus()) || "已失效".equals(p.getStatus())
                    || "待生效".equals(p.getStatus())) {
                // 人工状态保持不变
            } else {
                String s2 = computePolicyStatus(p.getEndDate());
                if (!s2.equals(p.getStatus())) {
                    p.setStatus(s2);
                    policyRepo.save(p);
                }
            }
        }
        return list;
    }

    private String computePolicyStatus(LocalDate endDate) {
        LocalDate today = LocalDate.now();
        if (endDate == null) return "有效";
        return endDate.isBefore(today) ? "过期"
                : endDate.isBefore(today.plusDays(30)) ? "临期" : "有效";
    }


    private Policy transitPolicy(String policyNo, String target, String action) {
        Policy p = policyRepo.findByPolicyNo(policyNo)
                .orElseThrow(() -> new IllegalArgumentException("无此保单：" + policyNo));
        if (!PolicyStatus.canTransit(p.getStatus(), target)) {
            throw new IllegalArgumentException("非法保单状态流转：" + p.getStatus() + " → " + target
                    + "（允许：" + PolicyStatus.TRANSITIONS.getOrDefault(p.getStatus(), java.util.Set.of()) + "）");
        }
        p.setStatus(target);
        return policyRepo.save(p);
    }

    /** 保单生效：待生效 → 有效 */
    public Policy activatePolicy(String policyNo) {
        return transitPolicy(policyNo, "有效", "保单生效");
    }

    /** 发起续保：有效/临期/过期 → 续保中 */
    public Policy renewPolicy(String policyNo) {
        return transitPolicy(policyNo, "续保中", "发起续保");
    }

    /** 续保完成：续保中 → 有效（到期日顺延一年），并解除因该保单过期导致的停飞 */
    public Policy renewDone(String policyNo, java.math.BigDecimal premium) {
        if (premium == null || premium.compareTo(java.math.BigDecimal.ZERO) <= 0) {
            throw new IllegalArgumentException("请填写续保保费（大于 0）");
        }
        // 原保单：续保中 → 已失效（保留为历史）
        Policy old = transitPolicy(policyNo, "已失效", "续保完成");
        java.time.LocalDate oldEnd = old.getEndDate();
        java.time.LocalDate newStart = oldEnd == null ? java.time.LocalDate.now() : oldEnd;
        java.time.LocalDate newEnd = newStart.plusYears(1);

        // 生成新保单（衔接原到期日），保单号沿用原号加续保序号
        int seq = renewalRepo.findByPolicyNo(policyNo).size() + 1;
        String newNo = policyNo + "-R" + seq;
        while (policyRepo.findByPolicyNo(newNo).isPresent()) {
            seq++;
            newNo = policyNo + "-R" + seq;
        }
        Policy fresh = new Policy();
        fresh.setPolicyNo(newNo);
        fresh.setDroneCode(old.getDroneCode());
        fresh.setInsurer(old.getInsurer());
        fresh.setType(old.getType());
        fresh.setAmount(old.getAmount());
        fresh.setPremium(premium);
        fresh.setStartDate(newStart);
        fresh.setEndDate(newEnd);
        fresh.setStatus(computePolicyStatus(newEnd));
        Policy saved = policyRepo.save(fresh);

        // 续保留痕
        PolicyRenewal renewal = new PolicyRenewal();
        renewal.setPolicyNo(policyNo);
        renewal.setDroneCode(old.getDroneCode());
        renewal.setRenewedAt(java.time.LocalDate.now());
        renewal.setOldEndDate(oldEnd);
        renewal.setNewEndDate(newEnd);
        renewal.setPremium(premium);
        renewalRepo.save(renewal);
        for (String code : droneCodes(saved.getDroneCode())) {
            boolean stillExpired = policyRepo.findAll().stream()
                    .filter(x -> droneCodes(x.getDroneCode()).contains(code))
                    .anyMatch(x -> "过期".equals(x.getStatus()));
            if (!stillExpired) {
                releaseGround(code, "保单续保恢复");
            }
        }
        return saved;
    }

    /** 保险/年检费用条目：按起始日期落在区间内归集 */
    public java.util.List<java.util.Map<String, Object>> costItems(String from, String to) {
        java.time.LocalDate f = java.time.LocalDate.parse(from);
        java.time.LocalDate t = java.time.LocalDate.parse(to);
        java.util.List<java.util.Map<String, Object>> list = new java.util.ArrayList<>();
        for (Policy p : policyRepo.findAll()) {
            java.math.BigDecimal amt = p.getPremium() == null ? java.math.BigDecimal.ZERO : p.getPremium();
            if (amt.compareTo(java.math.BigDecimal.ZERO) <= 0) continue;
            java.time.LocalDate at = p.getStartDate() == null ? p.getEndDate() : p.getStartDate();
            if (at == null || at.isBefore(f) || at.isAfter(t)) continue;
            java.util.Map<String, Object> m = new java.util.LinkedHashMap<>();
            m.put("droneCode", p.getDroneCode());
            m.put("type", "保险");
            m.put("amount", amt);
            m.put("occurredAt", at.toString());
            m.put("source", p.getPolicyNo());
            list.add(m);
        }
        for (InspectionRecord r : inspectionRepo.findAll()) {
            java.math.BigDecimal amt = r.getFee() == null ? java.math.BigDecimal.ZERO : r.getFee();
            if (amt.compareTo(java.math.BigDecimal.ZERO) <= 0) continue;
            java.time.LocalDate at = r.getInspectedAt() == null ? r.getNextDate() : r.getInspectedAt();
            if (at == null || at.isBefore(f) || at.isAfter(t)) continue;
            java.util.Map<String, Object> m = new java.util.LinkedHashMap<>();
            m.put("droneCode", r.getDroneCode());
            m.put("type", "年检");
            m.put("amount", amt);
            m.put("occurredAt", at.toString());
            m.put("source", "INS" + (r.getId() == null ? "" : r.getId()));
            list.add(m);
        }
        return list;
    }

    /** 证照恢复：停飞 → 在用（仅解除停飞态，其它状态不动） */
    private void releaseGround(String code, String reason) {
        droneRepo.findByCode(code).ifPresent(d -> {
            if ("停飞".equals(d.getStatus())) {
                String from = d.getStatus();
                d.setStatus("在用");
                logStatus(d, from, "在用", reason);
                droneRepo.save(d);
            }
        });
    }

    /** 证照过期 → 设备置“停飞” */
    public Drone groundByCertificate(String code, String reason) {
        Drone d = getDrone(code);
        if ("停飞".equals(d.getStatus()) || "报废".equals(d.getStatus())) {
            return d;
        }
        String from = d.getStatus();
        d.setStatus("停飞");
        logStatus(d, from, "停飞", reason);
        return droneRepo.save(d);
    }

    /** 失效：过期/续保中 → 已失效 */
    public Policy expirePolicy(String policyNo) {
        return transitPolicy(policyNo, "已失效", "保单失效");
    }

    public InspectionRecord addInspection(InspectionRecord r) {
        if (r.getNextDate() == null) throw new IllegalArgumentException("下次年检日期不能为空");
        if (r.getDroneCode() == null || r.getDroneCode().isBlank()) {
            throw new IllegalArgumentException("设备编号不能为空");
        }
        droneRepo.findByCode(r.getDroneCode().trim())
                .orElseThrow(() -> new IllegalArgumentException("设备不存在：" + r.getDroneCode()));
        r.setId(null);
        if (r.getInspectedAt() == null) r.setInspectedAt(LocalDate.now());
        // 计算剩余天数
        r.setRemainDays(ChronoUnit.DAYS.between(LocalDate.now(), r.getNextDate()));
        InspectionRecord saved = inspectionRepo.save(r);
        // 年检合格 → 恢复飞行资格（停飞 → 在用）
        if (r.getDroneCode() != null) {
            if ("合格".equals(r.getConclusion())) {
                releaseGround(r.getDroneCode(), "年检合格恢复");
            } else if ("不合格".equals(r.getConclusion())) {
                droneRepo.findByCode(r.getDroneCode()).ifPresent(d -> {
                    if (!"报废".equals(d.getStatus()) && !"停飞".equals(d.getStatus())) {
                        String from = d.getStatus();
                        d.setStatus("停飞");
                        logStatus(d, from, "停飞", "年检不合格");
                        droneRepo.save(d);
                    }
                });
            }
        }
        return saved;
    }

    public List<InspectionRecord> listInspections() {
        return inspectionRepo.findAllByOrderByInspectedAtDesc();
    }


    public Map<String, Object> indicators(String from, String to) {
        LocalDate f = LocalDate.parse(from), t = LocalDate.parse(to);
        Map<String, Object> faultStat;
        try {
            faultStat = maintenanceClient.faultStats(from, to);
        } catch (RuntimeException e) {
            faultStat = Map.of("faultCount", 0, "repeatedFaultCount", 0);
        }
        Double h = droneRepo.sumHours();
        Long rc = droneRepo.sumRepairs();
        BigDecimal pp = droneRepo.sumPurchase();

        Map<String, Object> m = new LinkedHashMap<>();
        // 档案完整度：每个设备 4 项（机型 / 购置价 / 四类部件 / 年检记录）填写率
        List<Drone> allDrones = droneRepo.findAll();
        java.util.Set<String> inspected = inspectionRepo.findAll().stream()
                .map(InspectionRecord::getDroneCode).collect(java.util.stream.Collectors.toSet());
        double completenessSum = 0;
        for (Drone d : allDrones) {
            int hit = 0;
            if (d.getModel() != null && !d.getModel().isBlank()) hit++;
            if (d.getPurchasePrice() != null && d.getPurchasePrice().compareTo(BigDecimal.ZERO) > 0) hit++;
            if (d.getPartsJson() != null && !d.getPartsJson().isBlank()) hit++;
            if (inspected.contains(d.getCode())) hit++;
            completenessSum += hit / 4.0 * 100;
        }
        double completeness = allDrones.isEmpty() ? 100 : completenessSum / allDrones.size();
        m.put("archiveCompleteness", Math.round(completeness * 10) / 10.0);

        m.put("droneCount", droneRepo.count());
        m.put("faultCount", faultStat.getOrDefault("faultCount", 0));
        m.put("repeatedFaultCount", faultStat.getOrDefault("repeatedFaultCount", 0));
        m.put("fleetTotalHours", h == null ? 0 : h);
        m.put("totalRepairCount", rc == null ? 0 : rc);
        m.put("totalPurchase", pp == null ? 0 : pp);
        return m;
    }
}
