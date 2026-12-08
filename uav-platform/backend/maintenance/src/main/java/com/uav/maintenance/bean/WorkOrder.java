package com.uav.maintenance.bean;

import jakarta.persistence.*;
import lombok.AllArgsConstructor;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;

@Data
@NoArgsConstructor
@AllArgsConstructor
@Entity
@Table(name = "work_order")
public class WorkOrder {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(unique = true, length = 32)
    private String orderNo;

    @Column(length = 16)
    private String type = "维修";

    private String droneCode;

    @Column(length = 255)
    private String items;

    @Column(length = 8)
    private String priority = "中";

    /** 状态：待处理/待审批/维修中/检验中/待出库/已关闭/已完成/已作废 */
    @Column(length = 16)
    private String status = WorkOrderStatus.PENDING;

    @Column(length = 32)
    private String approver;

    private LocalDate approveAt;

    @Column(length = 16)
    private String inspectResult;

    private LocalDate inspectAt;

    private LocalDate outboundAt;

    private LocalDate completedAt;

    private Double plannedHours = 0.0;

    private Double actualHours = 0.0;

    private BigDecimal laborRate = BigDecimal.valueOf(80);

    private BigDecimal partsCost = BigDecimal.ZERO;

    @Column(length = 32)
    private String reserveNo;

    @Column(length = 500)
    private String note;

    private LocalDate createdAt;

    private LocalDate closeAt;

    @ElementCollection(fetch = FetchType.EAGER)
    @CollectionTable(name = "order_part_line", joinColumns = @JoinColumn(name = "order_id"))
    private List<PartLine> lines = new ArrayList<>();

    /** 是否需要审批：大修/改装，或配件金额达到阈值（不落库，供前端与校验使用） */
    @jakarta.persistence.Transient
    public boolean isNeedApproval() {
        if ("大修".equals(type) || "改装".equals(type)) return true;
        if (lines == null || lines.isEmpty()) return false;
        java.math.BigDecimal total = java.math.BigDecimal.ZERO;
        for (PartLine l : lines) {
            int qty = l.getQty() == null ? 0 : l.getQty();
            java.math.BigDecimal price = l.getUnitPrice() == null ? java.math.BigDecimal.ZERO : l.getUnitPrice();
            java.math.BigDecimal amount = price.multiply(java.math.BigDecimal.valueOf(qty));
            if (price.compareTo(HIGH_VALUE_UNIT) >= 0) return true;
            total = total.add(amount);
        }
        return total.compareTo(HIGH_VALUE_TOTAL) >= 0;
    }

    /** 单件高价值阈值 */
    public static final java.math.BigDecimal HIGH_VALUE_UNIT = java.math.BigDecimal.valueOf(5000);
    /** 配件合计阈值 */
    public static final java.math.BigDecimal HIGH_VALUE_TOTAL = java.math.BigDecimal.valueOf(10000);
}
