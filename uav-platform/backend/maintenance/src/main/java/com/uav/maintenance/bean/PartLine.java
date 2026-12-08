package com.uav.maintenance.bean;

import jakarta.persistence.Column;
import jakarta.persistence.Embeddable;
import lombok.AllArgsConstructor;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.math.BigDecimal;

/** 配件更换明细行（嵌入工单） */
@Data
@NoArgsConstructor
@AllArgsConstructor
@Embeddable
public class PartLine {

    @Column(length = 32)
    private String partNo;

    @Column(length = 64)
    private String name;

    private Integer qty = 0;

    private BigDecimal unitPrice = BigDecimal.ZERO;

    /** 旧件去向：报废 / 返修 / 留存 */
    @Column(length = 16)
    private String oldPartDisposal;

    public PartLine(String partNo, String name, Integer qty, BigDecimal unitPrice) {
        this.partNo = partNo;
        this.name = name;
        this.qty = qty;
        this.unitPrice = unitPrice;
        this.oldPartDisposal = "留存";
    }
}
