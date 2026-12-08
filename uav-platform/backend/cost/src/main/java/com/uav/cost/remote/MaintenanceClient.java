package com.uav.cost.remote;

import org.springframework.cloud.openfeign.FeignClient;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestParam;

import java.math.BigDecimal;
import java.util.List;
import java.util.Map;

/** 维保计划服务远程客户端 */
@FeignClient(name = "cost-maintenance-client", url = "${remote.maintenance}")
public interface MaintenanceClient {

    @GetMapping("/api/orders")
    List<OrderView> orders(@RequestParam("status") String status,
                           @RequestParam("from") String from,
                           @RequestParam("to") String to);

    @GetMapping("/api/metrics")
    Map<String, Object> metrics(@RequestParam("from") String from, @RequestParam("to") String to);

    record OrderView(String orderNo, String droneCode, String type,
                     Double actualHours, BigDecimal laborRate, BigDecimal partsCost,
                     java.time.LocalDate closeAt) {}
}
