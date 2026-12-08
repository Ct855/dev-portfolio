package com.uav.maintenance.remote;

import org.springframework.cloud.openfeign.FeignClient;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;

import java.math.BigDecimal;
import java.time.LocalDate;

/** 成本统计服务远程客户端 */
@FeignClient(name = "maintenance-cost-client", url = "${remote.cost}")
public interface CostClient {

    @PostMapping("/api/costs")
    void addCost(@RequestBody CostView c);

    record CostView(String droneCode, String type, BigDecimal amount,
                    String sourceOrder, LocalDate occurredAt) {}
}
