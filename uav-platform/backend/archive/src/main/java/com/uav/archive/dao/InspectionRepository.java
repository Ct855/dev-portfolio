package com.uav.archive.dao;

import com.uav.archive.bean.InspectionRecord;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;

public interface InspectionRepository extends JpaRepository<InspectionRecord, Long> {
    List<InspectionRecord> findAllByOrderByInspectedAtDesc();
}
