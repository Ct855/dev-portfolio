package com.uav.flight.remote;

import org.springframework.cloud.openfeign.FeignClient;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestParam;

@FeignClient(name = "flight-maintenance-client", url = "${remote.maintenance}")
public interface MaintenanceClient {

    @PostMapping("/api/plans/recalc")
    void recalc(@RequestParam("droneCode") String droneCode);
}
