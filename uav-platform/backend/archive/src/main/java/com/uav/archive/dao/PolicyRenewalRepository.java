package com.uav.archive.dao;

import com.uav.archive.bean.PolicyRenewal;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;

/** 续保流水仓库 */
public interface PolicyRenewalRepository extends JpaRepository<PolicyRenewal, Long> {
    List<PolicyRenewal> findByPolicyNo(String policyNo);
}
