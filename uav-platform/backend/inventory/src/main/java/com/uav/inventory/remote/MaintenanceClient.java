package com.uav.inventory.remote;

import org.springframework.cloud.openfeign.FeignClient;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;

import java.math.BigDecimal;
import java.util.List;

/** 维保计划服务远程客户端 */
@FeignClient(name = "inventory-maintenance-client", url = "${remote.maintenance}")
public interface MaintenanceClient {

    /** 库存出库后回调工单，推进到已关闭 */
    @org.springframework.web.bind.annotation.PostMapping("/api/orders/{orderNo}/outbound-sync")
    void outboundSync(@PathVariable("orderNo") String orderNo,
                      @org.springframework.web.bind.annotation.RequestParam("amount") BigDecimal amount,
                      @org.springframework.web.bind.annotation.RequestHeader("X-Auth-Role") String role);

    @GetMapping("/api/orders/{orderNo}/requirements")
    Requirements requirements(@PathVariable("orderNo") String orderNo);

    record Requirements(String orderNo, String droneCode, List<Line> lines) {}

    record Line(String partNo, String name, int qty, BigDecimal unitPrice) {}
}
