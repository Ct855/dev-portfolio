package com.uav.inventory.bean;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import lombok.AllArgsConstructor;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.time.LocalDate;

/** 备件出入库/预占流水 */
@Data
@NoArgsConstructor
@AllArgsConstructor
@Entity
@Table(name = "stock_movement")
public class StockMovement {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(length = 32)
    private String partNo;

    /** 入库 / 预占 / 释放 / 出库 / 退库 / 核销 */
    @Column(length = 16)
    private String type;

    private Integer qty;

    /** 关联单号：工单号 / 预占单号 / 采购单号 */
    @Column(length = 32)
    private String refNo;

    @Column(length = 128)
    private String note;

    private LocalDate createdAt;
}
