package com.uav.inventory.dao;

import com.uav.inventory.bean.StockMovement;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;

public interface StockMovementRepository extends JpaRepository<StockMovement, Long> {

    List<StockMovement> findAllByOrderByCreatedAtDescIdDesc();

    List<StockMovement> findByPartNoOrderByCreatedAtDescIdDesc(String partNo);
}
