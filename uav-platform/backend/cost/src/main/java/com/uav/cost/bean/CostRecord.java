package com.uav.cost.bean;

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
@Table(name = "cost_record")
public class CostRecord {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    private String droneCode;

    @Column(length = 16)
    private String type;

    private BigDecimal amount;

    private LocalDate occurredAt;

    @Column(length = 32)
    private String sourceOrder;

    /** 台账状态：待归集/已归集/待调整/已调整/已锁定（见 CostStatus） */
    @Column(length = 16)
    private String status = "已归集";

    @Column(length = 255)
    private String note;
}
