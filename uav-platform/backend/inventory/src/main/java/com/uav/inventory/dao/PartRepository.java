package com.uav.inventory.dao;

import com.uav.inventory.bean.Part;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;

public interface PartRepository extends JpaRepository<Part, Long> {

    Optional<Part> findByPartNo(String partNo);

    List<Part> findAllByOrderByPartNo();
}
