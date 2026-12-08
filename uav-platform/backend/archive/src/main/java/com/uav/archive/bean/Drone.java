package com.uav.archive.bean;

import jakarta.persistence.*;
import lombok.AllArgsConstructor;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.math.BigDecimal;
import java.time.LocalDate;

@Data
@NoArgsConstructor
@AllArgsConstructor
@Entity
@Table(name = "drone")
public class Drone {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(nullable = false, unique = true, length = 32)
    private String code;

    @Column(length = 64)
    private String model;

    @Column(length = 16)
    private String status = "在用";

    private Double totalHours = 0.0;

    private Integer totalSorties = 0;

    private BigDecimal purchasePrice = BigDecimal.ZERO;

    private LocalDate lastRepairDate;

    private Integer repairCount = 0;

    /** 四类部件登记 */
    @Column(length = 500)
    private String partsJson;

    /** 当前装机电池编号 */
    @Column(length = 32)
    private String batteryNo;

    /** 电池 SOH 快照（回写值） */
    private Double batterySoh;

    @Column(length = 255)
    private String note;

    @Column(length = 64)
    private String dept;

    private LocalDate commissionedAt;

    /** 状态变更留痕（时间 / 原状态→新状态 / 原因）， */
    @Column(length = 1000)
    private String statusLog;
}
