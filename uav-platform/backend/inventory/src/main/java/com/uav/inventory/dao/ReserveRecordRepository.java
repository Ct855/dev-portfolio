package com.uav.inventory.dao;

import com.uav.inventory.bean.ReserveRecord;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;

public interface ReserveRecordRepository extends JpaRepository<ReserveRecord, Long> {

    Optional<ReserveRecord> findByOrderNo(String orderNo);

    List<ReserveRecord> findAllByOrderByCreatedAtDesc();
}
