package com.uav.battery.dao;

import com.uav.battery.bean.ChargeCycle;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;

public interface ChargeCycleRepository extends JpaRepository<ChargeCycle, Long> {

    List<ChargeCycle> findByBatteryNoOrderByCycleDateDesc(String batteryNo);
}
