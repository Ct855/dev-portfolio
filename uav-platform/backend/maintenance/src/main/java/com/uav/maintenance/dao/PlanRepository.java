package com.uav.maintenance.dao;

import com.uav.maintenance.bean.MaintenancePlan;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;

public interface PlanRepository extends JpaRepository<MaintenancePlan, Long> {

    List<MaintenancePlan> findAllByOrderByDroneCode();

    List<MaintenancePlan> findByDroneCode(String droneCode);

    long countByRemindLevel(String level);
}
