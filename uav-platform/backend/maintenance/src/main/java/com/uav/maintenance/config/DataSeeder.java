package com.uav.maintenance.config;

import com.uav.maintenance.bean.MaintenancePlan;
import com.uav.maintenance.bean.PartLine;
import com.uav.maintenance.bean.WorkOrder;
import com.uav.maintenance.bean.FaultRecord;
import com.uav.maintenance.dao.FaultRepository;
import com.uav.maintenance.dao.PlanRepository;
import com.uav.maintenance.dao.WorkOrderRepository;
import org.springframework.boot.CommandLineRunner;
import org.springframework.stereotype.Component;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.List;

@Component
public class DataSeeder implements CommandLineRunner {

    private final FaultRepository faultRepo;
    private final PlanRepository planRepo;
    private final WorkOrderRepository orderRepo;

    public DataSeeder(FaultRepository faultRepo, PlanRepository planRepo, WorkOrderRepository orderRepo) {
        this.faultRepo = faultRepo;
        this.planRepo = planRepo;
        this.orderRepo = orderRepo;
    }

    @Override
    public void run(String... args) {
        if (planRepo.count() > 0) return;

        // 保养计划
        planRepo.save(plan("UAV-001", "一级", 90, 50, 85, 315.0, 5, 8, "临期"));
        planRepo.save(plan("UAV-001", "二级", 180, 100, 60, 280.0, 120, 46, "正常"));
        planRepo.save(plan("UAV-002", "一级", 90, 50, 10, 180.0, 80, 9, "正常"));

        // 故障台账（原 archive 种子，迁入维保服务的故障库）
        faultRepo.save(fault("UAV-001", "动力", "1号电机异响，转速波动", "更换电机", 70, false, 6.0));
        faultRepo.save(fault("UAV-001", "动力", "电机温度过高告警", "更换电机+散热检查", 40, true, 8.5));
        faultRepo.save(fault("UAV-003", "飞控", "指南针校准失败", "返厂校准", 15, false, 24.0));

        // 历史已关闭工单（供成本统计演示"费用归集"）
        WorkOrder done = new WorkOrder();
        done.setOrderNo("WO00001");
        done.setType("故障处理");
        done.setDroneCode("UAV-001");
        done.setItems("更换1号电机（故障处理）");
        done.setPriority("高");
        done.setStatus("已完成");
        done.setPlannedHours(6.0);
        done.setActualHours(6.5);
        done.setLaborRate(BigDecimal.valueOf(80));
        done.setPartsCost(BigDecimal.valueOf(3200));
        done.setInspectResult("合格");
        done.setNote("历史工单：配件已出库，费用已归集");
        done.setCreatedAt(LocalDate.now().minusDays(25));
        done.setCloseAt(LocalDate.now().minusDays(20));
        done.setOutboundAt(LocalDate.now().minusDays(20));
        done.setCompletedAt(LocalDate.now().minusDays(19));
        done.setLines(List.of(new PartLine("P-002", "电机", 2, BigDecimal.valueOf(1600))));
        orderRepo.save(done);
    }

    private MaintenancePlan plan(String droneCode, String level, int calendarDays, int hoursInterval,
                                 int doneDaysAgo, double lastHours, int remainDays, int remainHours,
                                 String remindLevel) {
        MaintenancePlan p = new MaintenancePlan();
        p.setDroneCode(droneCode);
        p.setLevel(level);
        p.setCalendarIntervalDays(calendarDays);
        p.setHoursInterval(hoursInterval);
        p.setLastDoneAt(LocalDate.now().minusDays(doneDaysAgo));
        p.setLastDoneHours(lastHours);
        p.setNextDueAt(LocalDate.now().plusDays(remainDays));
        p.setRemainingDays(remainDays);
        p.setRemainingHours(remainHours);
        p.setRemindLevel(remindLevel);
        p.setStatus("临期".equals(remindLevel) ? "临期"
                : "逾期".equals(remindLevel) ? "逾期" : "正常");
        return p;
    }

    private FaultRecord fault(String droneCode, String category, String symptom, String handling,
                              int daysAgo, boolean repeated, double repairHours) {
        FaultRecord f = new FaultRecord();
        f.setDroneCode(droneCode);
        f.setCategory(category);
        f.setSymptom(symptom);
        f.setHandling(handling);
        f.setOccurredAt(LocalDate.now().minusDays(daysAgo));
        f.setRepeated(repeated);
        f.setRepairHours(repairHours);
        f.setStatus("已闭环");
        return f;
    }
}
