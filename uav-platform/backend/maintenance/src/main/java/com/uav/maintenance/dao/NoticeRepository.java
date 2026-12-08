package com.uav.maintenance.dao;

import com.uav.maintenance.bean.Notice;
import org.springframework.data.jpa.repository.JpaRepository;

import java.time.LocalDate;
import java.util.List;

public interface NoticeRepository extends JpaRepository<Notice, Long> {

    List<Notice> findAllByOrderByCreatedAtDescIdDesc();

    List<Notice> findByReadFlagFalseOrderByCreatedAtDescIdDesc();

    boolean existsByPlanIdAndLevelAndCreatedAt(Long planId, String level, LocalDate createdAt);

    long countByReadFlagFalse();
}
