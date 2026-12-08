package com.uav.maintenance.bean;

import jakarta.persistence.*;
import lombok.AllArgsConstructor;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.time.LocalDate;

@Data
@NoArgsConstructor
@AllArgsConstructor
@Entity
@Table(name = "fault_record")
public class FaultRecord {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(nullable = false, length = 32)
    private String droneCode;

    @Column(length = 32)
    private String category;

    @Column(length = 255)
    private String symptom;

    @Column(length = 255)
    private String handling;

    private LocalDate occurredAt;

    /** 是否重复故障（同设备同分类 90 天内 ≥2 次自动判定） */
    private Boolean repeated = false;

    /** 修复时长（小时，供 MTTR 计算） */
    private Double repairHours;

    /** 处理状态：待确认/已确认/已关联/已闭环/已忽略（见 FaultStatus） */
    @Column(length = 16)
    private String status = "待确认";

    @Column(length = 32)
    private String workOrderNo;

    @Column(length = 255)
    private String note;
}
