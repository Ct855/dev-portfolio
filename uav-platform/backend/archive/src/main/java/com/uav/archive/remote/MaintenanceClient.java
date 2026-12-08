package com.uav.archive.remote;

import org.springframework.cloud.openfeign.FeignClient;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestParam;

/** 维保计划服务远程客户端 */
@FeignClient(name = "archive-maintenance-client", url = "${remote.maintenance}")
public interface MaintenanceClient {

    /** 可靠性指标（故障台账已迁至维保服务） */
    @org.springframework.web.bind.annotation.GetMapping("/api/faults/stats")
    java.util.Map<String, Object> faultStats(@org.springframework.web.bind.annotation.RequestParam("from") String from,
                                            @org.springframework.web.bind.annotation.RequestParam("to") String to);


    @org.springframework.web.bind.annotation.PostMapping("/api/notices")
    void pushNotice(@org.springframework.web.bind.annotation.RequestBody java.util.Map<String, Object> body);


    @GetMapping("/api/orders/open")
    Boolean hasOpenOrder(@RequestParam("droneCode") String droneCode);
}
