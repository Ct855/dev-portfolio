package com.uav.archive.config;

import com.uav.archive.bean.InspectionRecord;
import com.uav.archive.bean.Policy;
import com.uav.archive.dao.InspectionRepository;
import com.uav.archive.dao.PolicyRepository;
import com.uav.archive.remote.MaintenanceClient;
import com.uav.archive.service.ArchiveService;
import java.util.LinkedHashMap;
import java.util.Map;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.util.List;

/** 定时任务：每日 02:00 判定保单到期状态与年检剩余天数 */
@Component
public class ArchiveScheduler {

    private static final Logger log = LoggerFactory.getLogger(ArchiveScheduler.class);

    private final PolicyRepository policyRepo;
    private final InspectionRepository inspectionRepo;
    private final MaintenanceClient maintenanceClient;
    private final ArchiveService archiveService;

    public ArchiveScheduler(PolicyRepository policyRepo, InspectionRepository inspectionRepo,
                            MaintenanceClient maintenanceClient, ArchiveService archiveService) {
        this.policyRepo = policyRepo;
        this.inspectionRepo = inspectionRepo;
        this.maintenanceClient = maintenanceClient;
        this.archiveService = archiveService;
    }

    @Scheduled(cron = "0 0 2 * * ?")
    public void dailyExpiryCheck() {
        LocalDate today = LocalDate.now();
        int policyChanged = 0, inspectionChanged = 0;

        List<Policy> policies = policyRepo.findAll();
        for (Policy p : policies) {
            if ("续保中".equals(p.getStatus()) || "已失效".equals(p.getStatus())) {
                continue;
            }
            String target;
            if ("待生效".equals(p.getStatus())) {
                if (p.getStartDate() != null && !p.getStartDate().isAfter(today)) {
                    target = compute(p.getEndDate());
                } else {
                    continue;
                }
            } else {
                target = compute(p.getEndDate());
            }
            if (target != null && !target.equals(p.getStatus())) {
                p.setStatus(target);
                policyRepo.save(p);
                policyChanged++;
            }
        }

        List<InspectionRecord> inspections = inspectionRepo.findAll();
        for (InspectionRecord r : inspections) {
            if (r.getNextDate() == null) continue;
            long days = ChronoUnit.DAYS.between(today, r.getNextDate());
            if (r.getRemainDays() == null || r.getRemainDays() != days) {
                r.setRemainDays(days);
                inspectionRepo.save(r);
                inspectionChanged++;
            }
        }

        // 过期证照 → 停飞 + 提醒
        for (Policy p : policies) {
            if ("临期".equals(p.getStatus()) || "过期".equals(p.getStatus())) {
                boolean expired = "过期".equals(p.getStatus());
                for (String code : ArchiveService.droneCodes(p.getDroneCode())) {
                    if (expired) {
                        ground(code, "保单过期（" + p.getPolicyNo() + "）");
                    }
                    pushNotice(code, "保单" + p.getStatus(),
                            p.getPolicyNo() + " 保单" + p.getStatus() + "（到期日 " + p.getEndDate() + "），请及时处理");
                }
            }
        }
        for (InspectionRecord r : inspections) {
            if (r.getRemainDays() != null && r.getRemainDays() <= 30) {
                boolean expired = r.getRemainDays() <= 0;
                if (expired) {
                    ground(r.getDroneCode(), "年检过期");
                }
                pushNotice(r.getDroneCode(), "年检" + (expired ? "过期" : "临期"),
                        "年检将于 " + r.getNextDate() + " 到期（剩余 " + r.getRemainDays() + " 天），请安排年检");
            }
        }
        log.info("每日到期判定完成：保单更新 {} 条，年检剩余天数更新 {} 条", policyChanged, inspectionChanged);
    }

    /** 证照过期 → 设备停飞（不影响其它状态机，重复调用安全） */
    private void ground(String droneCode, String reason) {
        try {
            archiveService.groundByCertificate(droneCode, reason);
        } catch (RuntimeException e) {
            log.warn("证照过期置停飞失败 {}：{}", droneCode, e.getMessage());
        }
    }

    private void pushNotice(String droneCode, String level, String content) {
        try {
            Map<String, Object> body = new LinkedHashMap<>();
            body.put("droneCode", droneCode);
            body.put("level", level);
            body.put("title", droneCode + " " + level);
            body.put("content", content);
            maintenanceClient.pushNotice(body);
        } catch (RuntimeException e) {
            log.warn("推送站内信失败：{}", e.getMessage());
        }
    }

    private String compute(LocalDate endDate) {
        if (endDate == null) return null;
        LocalDate today = LocalDate.now();
        if (endDate.isBefore(today)) return "过期";
        if (endDate.isBefore(today.plusDays(30))) return "临期";
        return "有效";
    }
}
