package com.uav.cost.bean;

import jakarta.persistence.*;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.time.LocalDate;

@Data
@NoArgsConstructor
@Entity
@Table(name = "fleet_assessment")
public class FleetAssessment {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    private LocalDate assessedAt;

    @Column(length = 32)
    private String period;

    private Double score;

    /** 等级：优≥90 / 良80-89 / 关注65-79 / 差<65 */
    @Column(length = 16)
    private String grade;

    @Column(length = 1000)
    private String detail;

    /** 评估状态：待评估/评估中/已评分/已生成建议/已导出（见 AssessmentStatus） */
    @Column(length = 16)
    private String status = "已评分";

    @Column(length = 32)
    private String modelVersion;

    /** 导出日志（时间 + 操作人 + 文件名的简要记录） */
    @Column(length = 1000)
    private String exportLog;
}
