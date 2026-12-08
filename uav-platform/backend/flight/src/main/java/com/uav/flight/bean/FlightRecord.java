package com.uav.flight.bean;

import jakarta.persistence.*;
import lombok.AllArgsConstructor;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.time.LocalDate;

@Data
@NoArgsConstructor
@AllArgsConstructor
@Entity
@Table(name = "flight_record")
public class FlightRecord {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(nullable = false, length = 32)
    private String droneCode;

    private LocalDate flightDate;

    @Column(length = 32)
    private String missionType;

    /** 飞行时长（小时，必须 >0） */
    private Double hours;

    /** 架次（必须 ≥1） */
    private Integer sorties;

    @Column(length = 32)
    private String operator;

    /** 数据状态：解析中/待补录/待审核/已驳回/已累计（见 FlightStatus） */
    @Column(length = 16)
    private String status = "待审核";

    @Column(length = 500)
    private String note;

    @Column(length = 32)
    private String sortieNo;

    @Column(length = 64)
    private String takeoffPlace;

    @Column(length = 64)
    private String landingPlace;
}
