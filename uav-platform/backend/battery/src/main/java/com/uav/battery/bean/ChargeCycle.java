package com.uav.battery.bean;

import jakarta.persistence.*;
import lombok.AllArgsConstructor;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.time.LocalDate;

@Data
@NoArgsConstructor
@AllArgsConstructor
@Entity
@Table(name = "charge_cycle")
public class ChargeCycle {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(nullable = false, length = 32)
    private String batteryNo;

    private LocalDate cycleDate;

    private Integer cycles = 1;

    private Double measuredCapacity;

    private Double temperature;
}
