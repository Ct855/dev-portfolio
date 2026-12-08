package com.uav.cost.remote;

import org.springframework.cloud.openfeign.FeignClient;
import org.springframework.web.bind.annotation.GetMapping;

import java.util.List;

/** 电池管理服务远程客户端 */
@FeignClient(name = "cost-battery-client", url = "${remote.battery}")
public interface BatteryClient {

    @GetMapping("/api/batteries")
    List<BatteryView> batteries();

    record BatteryView(String batteryNo, String model, Double soh, String healthLevel, String status) {}
}
