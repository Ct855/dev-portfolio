package com.uav.maintenance.bean;

import jakarta.persistence.*;
import lombok.AllArgsConstructor;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.time.LocalDate;

@Data
@NoArgsConstructor
@AllArgsConstructor
@Entity
@Table(name = "maintenance_plan")
public class MaintenancePlan {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    private String droneCode;

    @Column(length = 16)
    private String level;

    private Integer calendarIntervalDays = 90;

    private Integer hoursInterval = 50;

    private LocalDate lastDoneAt;

    private Double lastDoneHours = 0.0;

    private LocalDate nextDueAt;

    private Integer remainingDays = 0;

    private Integer remainingHours = 0;

    @Column(length = 16)
    private String remindLevel = "正常";

    /** 计划处理状态：正常/临期/逾期/已延期/已确认/已转工单/已完成（见 PlanStatus） */
    @Column(length = 16)
    private String status = PlanStatus.NORMAL;

    private LocalDate deferredTo;

    @Column(length = 255)
    private String note;

    private Integer advanceDays;

    private Integer advanceHours;

    private Integer sortiesInterval;
}
