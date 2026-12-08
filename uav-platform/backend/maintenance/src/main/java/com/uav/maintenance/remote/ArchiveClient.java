package com.uav.maintenance.remote;

import org.springframework.cloud.openfeign.FeignClient;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestParam;

import java.util.List;

@FeignClient(name = "maintenance-archive-client", url = "${remote.archive}")
public interface ArchiveClient {

    @GetMapping("/api/drones")
    List<DroneView> drones();

    @PostMapping("/api/drones/{code}/status")
    void changeStatus(@PathVariable("code") String code, @RequestParam("status") String status);

    @PostMapping("/api/drones/{code}/repair")
    void addRepair(@PathVariable("code") String code);

    record DroneView(String code, String model, String status, Double totalHours, Integer totalSorties) {}
}
