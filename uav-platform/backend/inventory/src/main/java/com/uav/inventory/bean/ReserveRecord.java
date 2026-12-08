package com.uav.inventory.bean;

import jakarta.persistence.*;
import lombok.AllArgsConstructor;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;

@Data
@NoArgsConstructor
@AllArgsConstructor
@Entity
@Table(name = "reserve_record")
public class ReserveRecord {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(nullable = false, unique = true, length = 32)
    private String orderNo;

    @Column(length = 32)
    private String reserveNo;

    @Column(length = 16)
    private String status;

    private BigDecimal amount = BigDecimal.ZERO;

    @Column(length = 255)
    private String advice;

    private LocalDate createdAt;

    @ElementCollection(fetch = FetchType.EAGER)
    @CollectionTable(name = "reserve_line", joinColumns = @JoinColumn(name = "reserve_id"))
    private List<ReserveLine> lines = new ArrayList<>();
}
