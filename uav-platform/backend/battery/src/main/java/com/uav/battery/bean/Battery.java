package com.uav.battery.bean;

import jakarta.persistence.*;
import lombok.AllArgsConstructor;
import lombok.Data;

import java.time.LocalDate;
import lombok.NoArgsConstructor;

@Data
@NoArgsConstructor
@AllArgsConstructor
@Entity
@Table(name = "battery")
public class Battery {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(nullable = false, unique = true, length = 32)
    private String batteryNo;

    @Column(length = 64)
    private String model;

    private Double ratedCapacity;

    private Integer ratedCycles = 500;

    private Integer cycleCount = 0;

    private Double measuredCapacity;

    /** SOH = 实测容量/额定容量（评估时计算） */
    private Double soh;

    @Column(length = 16)
    private String healthLevel = "未评估";

    /** 状态：在库/在用/建议停用/报废审批中/已报废（见 BatteryStatus） */
    @Column(length = 16)
    private String status = BatteryStatus.IN_STOCK;

    @Column(length = 255)
    private String scrapReason;

    private java.time.LocalDate scrapAppliedAt;

    @Column(length = 32)
    private String scrapApprover;

    private java.time.LocalDate scrappedAt;

    @Column(length = 255)
    private String note;

    @Column(length = 32)
    private String droneCode;

    private LocalDate purchaseDate;
}
