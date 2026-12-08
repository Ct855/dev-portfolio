package com.uav.maintenance.dao;

import com.uav.maintenance.bean.FaultRecord;
import org.springframework.data.jpa.repository.JpaRepository;

import java.time.LocalDate;
import java.util.List;

public interface FaultRepository extends JpaRepository<FaultRecord, Long> {

    List<FaultRecord> findByDroneCodeOrderByOccurredAtDesc(String droneCode);

    List<FaultRecord> findByOccurredAtBetweenOrderByOccurredAtDesc(LocalDate from, LocalDate to);

    long countByDroneCodeAndCategoryAndOccurredAtBetween(String droneCode, String category,
                                                         LocalDate from, LocalDate to);

    List<FaultRecord> findByWorkOrderNo(String workOrderNo);
}
