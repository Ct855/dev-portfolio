package com.uav.inventory.bean;

import jakarta.persistence.*;
import lombok.AllArgsConstructor;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.math.BigDecimal;

@Data
@NoArgsConstructor
@AllArgsConstructor
@Entity
@Table(name = "part")
public class Part {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(nullable = false, unique = true, length = 32)
    private String partNo;

    @Column(length = 64)
    private String name;

    @Column(length = 32)
    private String category;

    private Integer stock = 0;

    private Integer safetyStock = 0;

    private Integer reserved = 0;

    private BigDecimal unitPrice = BigDecimal.ZERO;

    @Column(length = 255)
    private String restockAdvice;

    /** 状态：在库可用/预占中/已出库/补货中/已核销（见 PartStatus） */
    @Column(length = 16)
    private String status = "在库可用";

    /** 可用量 = 库存 - 预占（计算属性） */
    public int getAvailable() {
        return (stock == null ? 0 : stock) - (reserved == null ? 0 : reserved);
    }

    @Column(length = 32)
    private String location;
}
