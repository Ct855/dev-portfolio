package com.uav.maintenance.dao;

import com.uav.maintenance.bean.WorkOrder;
import org.springframework.data.jpa.repository.JpaRepository;

import java.time.LocalDate;
import java.util.Collection;
import java.util.List;
import java.util.Optional;

public interface WorkOrderRepository extends JpaRepository<WorkOrder, Long> {

    Optional<WorkOrder> findByOrderNo(String orderNo);

    List<WorkOrder> findAllByOrderByCreatedAtDesc();

    List<WorkOrder> findByStatusOrderByCreatedAtDesc(String status);

    List<WorkOrder> findByStatusInOrderByCreatedAtDesc(Collection<String> statuses);

    List<WorkOrder> findByDroneCodeOrderByCreatedAtDesc(String droneCode);

    List<WorkOrder> findByStatusAndCloseAtBetweenOrderByCloseAtDesc(String status, LocalDate from, LocalDate to);

    List<WorkOrder> findByStatusInAndCloseAtBetweenOrderByCloseAtDesc(Collection<String> statuses, LocalDate from, LocalDate to);

    List<WorkOrder> findByDroneCodeAndStatusIn(String droneCode, List<String> statuses);

    long countByStatus(String status);

    long countByStatusIn(Collection<String> statuses);
}
