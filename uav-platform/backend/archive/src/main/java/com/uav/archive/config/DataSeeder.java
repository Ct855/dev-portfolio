package com.uav.archive.config;

import com.uav.archive.bean.Drone;
import com.uav.archive.bean.InspectionRecord;
import com.uav.archive.bean.Policy;
import com.uav.archive.dao.DroneRepository;
import com.uav.archive.dao.InspectionRepository;
import com.uav.archive.dao.PolicyRepository;
import org.springframework.boot.CommandLineRunner;
import org.springframework.stereotype.Component;

import java.math.BigDecimal;
import java.time.LocalDate;

@Component
public class DataSeeder implements CommandLineRunner {

    private final DroneRepository droneRepo;
    private final PolicyRepository policyRepo;
    private final InspectionRepository inspectionRepo;

    public DataSeeder(DroneRepository droneRepo,
                      PolicyRepository policyRepo, InspectionRepository inspectionRepo) {
        this.droneRepo = droneRepo;
        this.policyRepo = policyRepo;
        this.inspectionRepo = inspectionRepo;
    }

    @Override
    public void run(String... args) {
        if (droneRepo.count() > 0) return;

        droneRepo.save(drone("UAV-001", "M300 RTK", "在用", 326.5, 215, "128000", 8, 3));
        droneRepo.save(drone("UAV-002", "M350 RTK", "在用", 189.0, 132, "158000", 5, 1));
        droneRepo.save(drone("UAV-003", "Phantom 4 RTK", "停飞", 412.0, 305, "68000", 0, 0));

        // 故障（UAV-001 动力 60 天内两次 → 第二条自动判定为重复故障）

        policyRepo.save(new Policy(null, "POL2026001", "UAV-001", "平安保险", "机身一切险",
                new BigDecimal("35000"), LocalDate.now().minusMonths(2), LocalDate.now().plusMonths(10),
                new BigDecimal("6800"), "有效"));

        inspectionRepo.save(new InspectionRecord(null, "UAV-002", LocalDate.now().minusMonths(1),
                "省计量院", "合格", LocalDate.now().plusMonths(11), 335L, new BigDecimal("1200")));
    }

    private Drone drone(String code, String model, String status, double hours, int sorties,
                        String price, int monthsAgo, int repairs) {
        Drone d = new Drone();
        d.setCode(code);
        d.setModel(model);
        d.setStatus(status);
        d.setTotalHours(hours);
        d.setTotalSorties(sorties);
        d.setPurchasePrice(new BigDecimal(price));
        if (monthsAgo > 0) d.setLastRepairDate(LocalDate.now().minusMonths(monthsAgo));
        d.setRepairCount(repairs);
        d.setPartsJson("{\"机架\":\"" + code + "-F\",\"动力\":\"" + code + "-P\",\"飞控\":\"" + code + "-C\",\"载荷\":\"" + code + "-L\"}");
        return d;
    }}
