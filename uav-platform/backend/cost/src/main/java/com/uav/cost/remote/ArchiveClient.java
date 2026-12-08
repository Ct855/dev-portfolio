package com.uav.cost.remote;

import org.springframework.cloud.openfeign.FeignClient;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestParam;

import java.util.Map;

@FeignClient(name = "cost-archive-client", url = "${remote.archive}")
public interface ArchiveClient {

    @GetMapping("/api/cost-items")
    java.util.List<java.util.Map<String, Object>> costItems(@org.springframework.web.bind.annotation.RequestParam("from") String from,
                                                           @org.springframework.web.bind.annotation.RequestParam("to") String to);

    @GetMapping("/api/indicators")
    Map<String, Object> indicators(@RequestParam("from") String from, @RequestParam("to") String to);
}
