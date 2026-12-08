package com.uav.inventory.bean;

import jakarta.persistence.Column;
import jakarta.persistence.Embeddable;
import lombok.AllArgsConstructor;
import lombok.Data;
import lombok.NoArgsConstructor;

@Data
@NoArgsConstructor
@AllArgsConstructor
@Embeddable
public class ReserveLine {

    @Column(length = 32)
    private String partNo;

    private Integer qty = 0;
}
