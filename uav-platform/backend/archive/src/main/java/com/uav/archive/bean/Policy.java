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
@Table(name = "policy")
public class Policy {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(unique = true, length = 32)
    private String policyNo;

    private String droneCode;

    @Column(length = 64)
    private String insurer;

    @Column(length = 64)
    private String type;

    private BigDecimal amount;

    private LocalDate startDate;

    private LocalDate endDate;

    /** 保费（元），用于成本归集 */
    @Column(precision = 12, scale = 2)
    private java.math.BigDecimal premium = java.math.BigDecimal.ZERO;

    @Column(length = 16)
    private String status;
}
