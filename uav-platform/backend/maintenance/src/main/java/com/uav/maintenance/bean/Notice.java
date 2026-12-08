package com.uav.maintenance.bean;

import jakarta.persistence.*;
import lombok.AllArgsConstructor;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.time.LocalDate;

/** 站内信 */
@Data
@NoArgsConstructor
@AllArgsConstructor
@Entity
@Table(name = "notice")
public class Notice {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    private Long planId;

    @Column(length = 32)
    private String droneCode;

    @Column(length = 16)
    private String level;

    @Column(length = 200)
    private String title;

    @Column(length = 500)
    private String content;

    /** 接收角色（空 = 全员可见） */
    @Column(length = 20)
    private String targetRole;

    private Boolean readFlag = false;

    private LocalDate createdAt;
}
