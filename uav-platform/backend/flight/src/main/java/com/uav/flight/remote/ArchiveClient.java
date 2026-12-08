package com.uav.flight.remote;

import org.springframework.cloud.openfeign.FeignClient;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestParam;

@FeignClient(name = "flight-archive-client", url = "${remote.archive}")
public interface ArchiveClient {

    @GetMapping("/api/drones/{code}")
    DroneView drone(@PathVariable("code") String code);

    @PostMapping("/api/drones/{code}/accumulation")
    void accumulation(@PathVariable("code") String code,
                      @RequestParam("hours") double hours,
                      @RequestParam("sorties") int sorties);

    @PostMapping("/api/drones/{code}/rollback-accumulation")
    void rollbackAccumulation(@PathVariable("code") String code,
                              @RequestParam("hours") double hours,
                              @RequestParam("sorties") int sorties);

    record DroneView(String code, String model, String status, Double totalHours, Integer totalSorties) {}
}
