package com.uav.maintenance.remote;

import org.springframework.cloud.openfeign.FeignClient;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestParam;

import java.math.BigDecimal;
import java.util.List;

/** 备件库存服务远程客户端 */
@FeignClient(name = "maintenance-inventory-client", url = "${remote.inventory}")
public interface InventoryClient {

    @GetMapping("/api/parts")
    List<PartView> parts();

    record PartView(String partNo, String name, BigDecimal unitPrice, Integer stock, Integer available, String status) {}

    @PostMapping("/api/parts/reserve")
    ReserveResult reserve(@RequestBody ReserveRequest req);

    @PostMapping("/api/parts/dispatch")
    ReserveResult dispatch(@RequestParam("orderNo") String orderNo);

    @PostMapping("/api/parts/release")
    ReserveResult release(@RequestParam("orderNo") String orderNo);

    /** 查询预占单状态（出库失败时核对是「已由库存侧出库」还是真失败） */
    @org.springframework.web.bind.annotation.GetMapping("/api/parts/reserve")
    ReserveInfo reserveInfo(@RequestParam("orderNo") String orderNo);

    record ReserveInfo(String orderNo, String reserveNo, String status, BigDecimal amount, String advice) {}

    record ReserveRequest(String orderNo, List<Line> lines) {}

    record Line(String partNo, int qty) {}

    record ReserveResult(boolean ok, String reserveNo, String status,
                         BigDecimal amount, String advice, List<String> shortages) {}
}
