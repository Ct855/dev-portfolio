package com.uav.battery.config;

import com.uav.battery.bean.Battery;
import com.uav.battery.bean.ChargeCycle;
import com.uav.battery.dao.BatteryRepository;
import com.uav.battery.dao.ChargeCycleRepository;
import org.springframework.boot.CommandLineRunner;
import org.springframework.stereotype.Component;

import java.time.LocalDate;

@Component
public class DataSeeder implements CommandLineRunner {

    private final BatteryRepository batteryRepo;
    private final ChargeCycleRepository cycleRepo;

    public DataSeeder(BatteryRepository batteryRepo, ChargeCycleRepository cycleRepo) {
        this.batteryRepo = batteryRepo;
        this.cycleRepo = cycleRepo;
    }

    @Override
    public void run(String... args) {
        if (batteryRepo.count() > 0) return;
        Battery b1 = new Battery();
        b1.setBatteryNo("BAT-001"); b1.setModel("TB60 电池包"); b1.setRatedCapacity(22000.0);
        b1.setRatedCycles(500); b1.setCycleCount(156); b1.setMeasuredCapacity(18900.0);
        b1.setHealthLevel("未评估"); b1.setStatus("在用");
        batteryRepo.save(b1);

        Battery b2 = new Battery();
        b2.setBatteryNo("BAT-002"); b2.setModel("TB65 电池包"); b2.setRatedCapacity(26000.0);
        b2.setRatedCycles(500); b2.setCycleCount(88); b2.setMeasuredCapacity(24200.0);
        b2.setHealthLevel("未评估"); b2.setStatus("在库");
        batteryRepo.save(b2);
        cycleRepo.save(new ChargeCycle(null, "BAT-001", LocalDate.now().minusDays(7), 10, 19100.0, 28.5));
        cycleRepo.save(new ChargeCycle(null, "BAT-002", LocalDate.now().minusDays(3), 5, 24200.0, 26.0));
    }
}
