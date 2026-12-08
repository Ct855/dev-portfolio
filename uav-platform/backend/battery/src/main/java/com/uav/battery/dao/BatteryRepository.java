package com.uav.battery.dao;

import com.uav.battery.bean.Battery;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;

public interface BatteryRepository extends JpaRepository<Battery, Long> {

    Optional<Battery> findByBatteryNo(String batteryNo);

    boolean existsByBatteryNo(String batteryNo);

    List<Battery> findAllByOrderByBatteryNo();

    long countByStatus(String status);
}
