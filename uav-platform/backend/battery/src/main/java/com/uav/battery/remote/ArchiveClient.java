package com.uav.battery.remote;

import org.springframework.cloud.openfeign.FeignClient;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestParam;

/** 档案服务远程客户端：电池装机 / 评估 / 报废时回写当前装机电池与 SOH 快照 */
@FeignClient(name = "archive-service", url = "${remote.archive:http://archive:8101/archive}")
public interface ArchiveClient {

    @PostMapping("/api/drones/{code}/battery")
    void updateBattery(@PathVariable("code") String code,
                       @RequestParam("batteryNo") String batteryNo,
                       @RequestParam(value = "soh", required = false) Double soh);
}
