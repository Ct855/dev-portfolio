package com.uav.archive.dao;

import com.uav.archive.bean.Policy;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;

public interface PolicyRepository extends JpaRepository<Policy, Long> {

    java.util.Optional<Policy> findByPolicyNo(String policyNo);
    List<Policy> findAllByOrderByEndDate();
}
