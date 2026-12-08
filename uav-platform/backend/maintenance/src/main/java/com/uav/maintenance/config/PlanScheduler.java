package com.uav.maintenance.config;

import com.uav.maintenance.service.MaintenanceService;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

/** 定时任务：每日 02:00 重算全部保养计划（双门限）并推送站内信 */
@Component
public class PlanScheduler {

    private static final Logger log = LoggerFactory.getLogger(PlanScheduler.class);

    private final MaintenanceService service;

    public PlanScheduler(MaintenanceService service) {
        this.service = service;
    }

    /** 每日 03:00 自动补偿：重试缺件/失败的预占 */
    @Scheduled(cron = "0 0 3 * * ?")
    public void dailyAutoRetry() {
        try {
            Object r = service.autoRetryReserves();
            log.info("每日 03:00 补偿重试完成：{}", r);
        } catch (RuntimeException e) {
            log.warn("补偿重试失败：{}", e.getMessage());
        }
    }

    @Scheduled(cron = "0 0 2 * * ?")
    public void dailyRecalc() {
        try {
            Object r = service.recalc("");
            log.info("每日 02:00 保养周期重算完成：{}", r);
        } catch (RuntimeException e) {
            log.warn("每日保养重算失败：{}", e.getMessage());
        }
    }
}