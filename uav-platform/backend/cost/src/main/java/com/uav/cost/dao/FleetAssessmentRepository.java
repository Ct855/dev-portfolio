package com.uav.cost.dao;

import com.uav.cost.bean.FleetAssessment;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;

public interface FleetAssessmentRepository extends JpaRepository<FleetAssessment, Long> {

    List<FleetAssessment> findAllByOrderByAssessedAtDesc();
}
