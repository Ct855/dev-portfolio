package com.uav.cost.dao;

import com.uav.cost.bean.CostRecord;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;

public interface CostRecordRepository extends JpaRepository<CostRecord, Long> {

    boolean existsBySourceOrderAndTypeAndDroneCode(String sourceOrder, String type, String droneCode);

    List<CostRecord> findAllByOrderByOccurredAtDesc();
}
