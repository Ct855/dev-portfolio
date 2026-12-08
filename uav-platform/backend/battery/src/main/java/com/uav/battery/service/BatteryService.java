package com.uav.battery.service;

import com.uav.battery.bean.Battery;
import com.uav.battery.bean.BatteryStatus;
import com.uav.battery.bean.ChargeCycle;
import com.uav.battery.dao.BatteryRepository;
import com.uav.battery.dao.ChargeCycleRepository;
import com.uav.battery.remote.ArchiveClient;
import com.uav.battery.remote.MaintenanceClient;
import java.util.LinkedHashMap;
import feign.FeignException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDate;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

@Service
public class BatteryService {

    private final BatteryRepository batteryRepo;
    private final ChargeCycleRepository cycleRepo;
    private final ArchiveClient archiveClient;
    private final MaintenanceClient maintenanceClient;

    public BatteryService(BatteryRepository batteryRepo, ChargeCycleRepository cycleRepo,
                          ArchiveClient archiveClient, MaintenanceClient maintenanceClient) {
        this.batteryRepo = batteryRepo;
        this.cycleRepo = cycleRepo;
        this.archiveClient = archiveClient;
        this.maintenanceClient = maintenanceClient;
    }

    private void warnScrap(Battery b, String level, String content) {
        try {
            Map<String, Object> body = new LinkedHashMap<>();
            body.put("droneCode", b.getDroneCode());
            body.put("level", level);
            body.put("title", "电池 " + b.getBatteryNo() + " " + level);
            body.put("content", content);
            maintenanceClient.pushNotice(body);
        } catch (RuntimeException e) {
            b.setNote((b.getNote() == null || b.getNote().isBlank() ? "" : b.getNote() + "；")
                    + "报废预警推送失败：" + e.getMessage());
            batteryRepo.save(b);
        }
    }

    private void writeBack(Battery b) {
        if (b.getDroneCode() == null || b.getDroneCode().isBlank()) return;
        try {
            archiveClient.updateBattery(b.getDroneCode(), b.getBatteryNo(), b.getSoh());
        } catch (FeignException e) {
            b.setNote((b.getNote() == null || b.getNote().isBlank() ? "" : b.getNote() + "；")
                    + "档案回写失败：" + e.contentUTF8());
            batteryRepo.save(b);
        }
    }

    public List<Battery> list() {
        return batteryRepo.findAllByOrderByBatteryNo();
    }

    public Battery get(String batteryNo) {
        return batteryRepo.findByBatteryNo(batteryNo)
                .orElseThrow(() -> new IllegalArgumentException("无此电池：" + batteryNo));
    }

    /** 登记电池档案：初始状态＝在库 */
    public Battery add(Battery b) {
        if (b.getBatteryNo() == null || b.getBatteryNo().isBlank()) {
            throw new IllegalArgumentException("电池编号不能为空");
        }
        if (batteryRepo.existsByBatteryNo(b.getBatteryNo())) {
            throw new IllegalArgumentException("电池编号已存在：" + b.getBatteryNo());
        }
        b.setId(null);
        if (b.getRatedCapacity() == null) throw new IllegalArgumentException("额定容量不能为空");
        if (b.getMeasuredCapacity() == null) b.setMeasuredCapacity(b.getRatedCapacity());
        b.setCycleCount(0);
        b.setSoh(null);
        b.setHealthLevel("未评估");
        b.setStatus(BatteryStatus.IN_STOCK);
        return batteryRepo.save(b);
    }

    /** 登记充放电记录：累计循环数 + 更新实测容量（在库/在用/建议停用均可登记） */
    @Transactional
    public Battery addCycle(String batteryNo, ChargeCycle c) {
        Battery b = get(batteryNo);
        if (b.getStatus() != null && BatteryStatus.SCRAPPED.equals(b.getStatus())) {
            throw new IllegalArgumentException("已报废电池不可再登记充放电记录");
        }
        if (c.getCycles() == null || c.getCycles() < 1) throw new IllegalArgumentException("循环数至少为 1");
        if (c.getMeasuredCapacity() == null) throw new IllegalArgumentException("实测容量不能为空");
        // 按本次登记的循环数累加（以前写死 1，导致填多少都只加 1）
        int addCycles = c.getCycles();
        c.setId(null);
        c.setBatteryNo(batteryNo);
        if (c.getCycleDate() == null) c.setCycleDate(LocalDate.now());
        cycleRepo.save(c);
        b.setCycleCount((b.getCycleCount() == null ? 0 : b.getCycleCount()) + addCycles);
        b.setMeasuredCapacity(c.getMeasuredCapacity());
        return batteryRepo.save(b);
    }

    /** 评估电池健康度：SOH = 实测容量/额定容量 */
    public Battery assess(String batteryNo) {
        Battery b = get(batteryNo);
        if (b.getRatedCapacity() == null || b.getRatedCapacity() <= 0) {
            throw new IllegalArgumentException("额定容量数据异常");
        }
        // 无实测容量时按循环数折算（额定循环用尽 ≈ 容量衰减 20%），并在备注标注来源
        if (b.getMeasuredCapacity() == null) {
            if (b.getCycleCount() == null || b.getRatedCycles() == null || b.getRatedCycles() <= 0) {
                throw new IllegalArgumentException("尚无实测容量，且循环数据不全，请先登记充放电记录");
            }
            double ratio = Math.min(1.0, (double) b.getCycleCount() / b.getRatedCycles());
            double est = Math.round((100 - ratio * 20) * 10) / 10.0;
            double estCap = b.getRatedCapacity() * est / 100.0;
            b.setMeasuredCapacity(Math.round(estCap * 10) / 10.0);
            b.setNote((b.getNote() == null || b.getNote().isBlank() ? "" : b.getNote() + "；")
                    + "无实测容量，按循环 " + b.getCycleCount() + "/" + b.getRatedCycles() + " 折算 SOH≈" + est + "%");
        }
        double soh = b.getMeasuredCapacity() / b.getRatedCapacity() * 100;
        soh = Math.round(soh * 10) / 10.0;
        b.setSoh(soh);
        String level;
        if (soh >= 90) level = "优";
        else if (soh >= 80) level = "良";
        else if (soh >= 70) level = "注意";
        else level = "差";
        b.setHealthLevel(level);

        boolean sohAlarm = soh < 70;
        boolean cycleAlarm = b.getCycleCount() != null && b.getRatedCycles() != null
                && b.getRatedCycles() > 0 && b.getCycleCount() >= b.getRatedCycles() * 0.9;
        if ((sohAlarm || cycleAlarm) && BatteryStatus.canTransit(b.getStatus(), BatteryStatus.SUGGEST_STOP)) {
            b.setStatus(BatteryStatus.SUGGEST_STOP);
            b.setNote((b.getNote() == null || b.getNote().isBlank() ? "" : b.getNote() + "；")
                    + (sohAlarm ? "SOH " + soh + "% 低于 70%" : "循环数 " + b.getCycleCount() + " 达额定 90%"));
        }
        Battery saved = batteryRepo.save(b);
        writeBack(saved);
        if (saved.getSoh() != null && saved.getSoh() < 70) {
            warnScrap(saved, "报废预警", "SOH " + saved.getSoh() + "% 低于 70%，建议停用并提交报废审批");
        }
        return saved;
    }


    /** 回滚迁移：建议停用 → 在用（管理员授权继续使用，需说明） */
    public Battery reactivate(String batteryNo, String reason) {
        Battery b = get(batteryNo);
        com.uav.battery.bean.BatteryStatus.check(b.getStatus(), com.uav.battery.bean.BatteryStatus.IN_USE);
        b.setStatus(com.uav.battery.bean.BatteryStatus.IN_USE);
        b.setNote((b.getNote() == null || b.getNote().isBlank() ? "" : b.getNote() + "；")
                + "管理员授权回用：" + (reason == null || reason.isBlank() ? "复检合格" : reason));
        Battery saved = batteryRepo.save(b);
        writeBack(saved);
        return saved;
    }

    /** 在库 → 在用 */
    public Battery install(String batteryNo, String droneCode) {
        if (droneCode == null || droneCode.isBlank()) {
            throw new IllegalArgumentException("装机需指定无人机编号");
        }
        Battery cur = get(batteryNo);
        if (BatteryStatus.SUGGEST_STOP.equals(cur.getStatus())) {
            throw new IllegalArgumentException("电池处于「建议停用」，需管理员授权回用（先调用 /reactivate）后才可装机");
        }
        Battery b = transit(batteryNo, BatteryStatus.IN_USE, "装机到 " + droneCode);
        b.setDroneCode(droneCode.trim());
        b = batteryRepo.save(b);
        writeBack(b);
        return b;
    }

    /** 更换电池：生成「更换电池」工单（跨服务：维保计划服务建单） */
    public Battery replaceBattery(String batteryNo, String reason) {
        Battery b = get(batteryNo);
        if (b.getDroneCode() == null || b.getDroneCode().isBlank()) {
            throw new IllegalArgumentException("电池当前未装机，无需更换工单");
        }
        java.util.Map<String, Object> body = new java.util.LinkedHashMap<>();
        body.put("droneCode", b.getDroneCode());
        body.put("type", "维修");
        body.put("items", "更换电池：" + batteryNo + (reason == null || reason.isBlank() ? "" : "（" + reason + "）"));
        body.put("priority", "高");
        try {
            maintenanceClient.createWorkOrder(body);
        } catch (feign.FeignException e) {
            throw new IllegalArgumentException("维保服务不可用（建单失败）：" + e.contentUTF8());
        }
        b.setNote((b.getNote() == null || b.getNote().isBlank() ? "" : b.getNote() + "；")
                + "已生成更换电池工单" + (reason == null || reason.isBlank() ? "" : "：" + reason));
        return batteryRepo.save(b);
    }

    /** 在用 → 在库（拆下归还） */
    public Battery remove(String batteryNo) {
        Battery b = transit(batteryNo, BatteryStatus.IN_STOCK, "拆下归还入库");
        b.setDroneCode(null);
        return batteryRepo.save(b);
    }

    /** 在库/在用/建议停用 → 报废审批中（提交报废，鼓包/损伤可直接提交） */
    public Battery submitScrap(String batteryNo, String reason) {
        Battery b = get(batteryNo);
        BatteryStatus.check(b.getStatus(), BatteryStatus.SCRAP_APPLYING);
        b.setStatus(BatteryStatus.SCRAP_APPLYING);
        b.setScrapReason(reason == null || reason.isBlank() ? "SOH 低于阈值" : reason);
        b.setScrapAppliedAt(LocalDate.now());
        Battery saved = batteryRepo.save(b);
        warnScrap(saved, "报废申请", "已提交报废审批，原因：" + saved.getScrapReason());
        return saved;
    }

    /** 报废审批中 → 已报废（通过）/ 建议停用（驳回） */
    public Battery approveScrap(String batteryNo, boolean approved, String approver) {
        Battery b = get(batteryNo);
        if (!BatteryStatus.SCRAP_APPLYING.equals(b.getStatus())) {
            throw new IllegalArgumentException("电池状态为「" + b.getStatus() + "」，仅报废审批中可审批");
        }
        if (approved) {
            BatteryStatus.check(b.getStatus(), BatteryStatus.SCRAPPED);
            b.setStatus(BatteryStatus.SCRAPPED);
            b.setScrappedAt(LocalDate.now());
        } else {
            BatteryStatus.check(b.getStatus(), BatteryStatus.SUGGEST_STOP);
            b.setStatus(BatteryStatus.SUGGEST_STOP);
        }
        b.setScrapApprover(approver == null || approver.isBlank() ? "系统" : approver);
        return batteryRepo.save(b);
    }

    private Battery transit(String batteryNo, String target, String action) {
        Battery b = get(batteryNo);
        BatteryStatus.check(b.getStatus(), target);
        b.setStatus(target);
        b.setNote((b.getNote() == null || b.getNote().isBlank() ? "" : b.getNote() + "；") + action);
        return batteryRepo.save(b);
    }

    public List<ChargeCycle> cycles(String batteryNo) {
        return cycleRepo.findByBatteryNoOrderByCycleDateDesc(batteryNo);
    }

    public Map<String, Long> statusSummary() {
        Map<String, Long> m = new LinkedHashMap<>();
        for (String s : BatteryStatus.ALL) {
            m.put(s, batteryRepo.countByStatus(s));
        }
        return m;
    }
}
