package com.uav.archive.dao;

import com.uav.archive.bean.Drone;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;

import java.util.List;
import java.util.Optional;

public interface DroneRepository extends JpaRepository<Drone, Long> {

    Optional<Drone> findByCode(String code);

    boolean existsByCode(String code);

    List<Drone> findByCodeContainingOrderByCode(String keyword);

    List<Drone> findAllByOrderByCode();

    /** 机队累计飞行时长（供 MTBF 计算） */
    @Query("select sum(d.totalHours) from Drone d")
    Double sumHours();

    @Query("select sum(d.repairCount) from Drone d")
    Long sumRepairs();

    @Query("select sum(d.purchasePrice) from Drone d")
    java.math.BigDecimal sumPurchase();
}
