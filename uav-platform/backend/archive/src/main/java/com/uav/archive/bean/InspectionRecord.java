package com.uav.archive.bean;

import jakarta.persistence.*;
import lombok.AllArgsConstructor;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.time.LocalDate;

@Data
@NoArgsConstructor
@AllArgsConstructor
@Entity
@Table(name = "inspection_record")
public class InspectionRecord {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    private String droneCode;

    private LocalDate inspectedAt;

    @Column(length = 64)
    private String org;

    @Column(length = 16)
    private String conclusion;

    private LocalDate nextDate;

    private Long remainDays;

    /** 年检费用（元），用于成本归集 */
    @Column(precision = 12, scale = 2)
    private java.math.BigDecimal fee = java.math.BigDecimal.ZERO;
}
