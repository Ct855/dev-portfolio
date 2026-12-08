package com.uav.archive.bean;

import jakarta.persistence.*;
import lombok.AllArgsConstructor;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.math.BigDecimal;
import java.time.LocalDate;

/** 续保流水：每次续保记一条，作为成本归集依据 */
@Data
@NoArgsConstructor
@AllArgsConstructor
@Entity
@Table(name = "policy_renewal")
public class PolicyRenewal {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(length = 32)
    private String policyNo;

    private String droneCode;

    private LocalDate renewedAt;

    private LocalDate oldEndDate;

    private LocalDate newEndDate;

    @Column(precision = 12, scale = 2)
    private BigDecimal premium = BigDecimal.ZERO;
}
