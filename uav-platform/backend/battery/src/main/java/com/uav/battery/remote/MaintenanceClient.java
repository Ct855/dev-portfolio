package com.uav.battery.remote;

import org.springframework.cloud.openfeign.FeignClient;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;

import java.util.Map;

/** 维保服务远程客户端：电池报废预警写入站内信 */
@FeignClient(name = "maintenance-service", url = "${remote.maintenance:http://maintenance:8103/maintenance}")
public interface MaintenanceClient {

    @PostMapping("/api/orders")
    void createWorkOrder(@RequestBody java.util.Map<String, Object> body);

    @PostMapping("/api/notices")
    void pushNotice(@RequestBody Map<String, Object> body);
}
