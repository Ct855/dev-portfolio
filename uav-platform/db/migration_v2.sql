-- =============================================================
-- V2 迁移脚本：按实验三状态机补齐字段与状态值（MySQL 部署形态）
-- 适用：已存在 v1 数据的 uav_* 七个库；H2 内存库无需执行（JPA 自动建表）
-- 执行：mysql -u root -p < migration_v2.sql
-- =============================================================

-- ---------- uav_maintenance：工单 8 态 + 保养计划 8 态 + 站内信 ----------
USE uav_maintenance;

ALTER TABLE work_order
    ADD COLUMN approver        VARCHAR(32)  NULL COMMENT '审批人（待审批流转用）',
    ADD COLUMN approve_at      DATE         NULL COMMENT '审批日期',
    ADD COLUMN inspect_result  VARCHAR(16)  NULL COMMENT '检验结论：合格/不合格',
    ADD COLUMN inspect_at      DATE         NULL COMMENT '检验日期',
    ADD COLUMN outbound_at     DATE         NULL COMMENT '配件出库日期',
    ADD COLUMN completed_at    DATE         NULL COMMENT '费用归集（归档）日期',
    MODIFY COLUMN status VARCHAR(16) NOT NULL DEFAULT '待处理'
        COMMENT '待处理/待审批/维修中/检验中/待出库/已关闭/已完成/已作废';

-- 旧数据：历史"已关闭"工单视为已完成（费用已归集）
UPDATE work_order SET status = '已完成', completed_at = close_at
 WHERE status = '已关闭' AND close_at IS NOT NULL;

ALTER TABLE maintenance_plan
    ADD COLUMN status      VARCHAR(16) NOT NULL DEFAULT '正常'
        COMMENT '正常/临期/逾期/已延期/已确认/已转工单/已完成',
    ADD COLUMN deferred_to DATE        NULL COMMENT '延期到期日',
    ADD COLUMN note        VARCHAR(255) NULL COMMENT '处理备注';

-- 按提醒级别初始化计划状态
UPDATE maintenance_plan SET status = remind_level
 WHERE remind_level IN ('临期', '逾期') AND (status IS NULL OR status = '正常');

CREATE TABLE IF NOT EXISTS notice (
    id          BIGINT       NOT NULL AUTO_INCREMENT PRIMARY KEY,
    plan_id     BIGINT       NULL COMMENT '关联保养计划',
    drone_code  VARCHAR(32)  NULL,
    level       VARCHAR(16)  NULL COMMENT '临期/逾期',
    title       VARCHAR(200) NULL,
    content     VARCHAR(500) NULL,
    read_flag   TINYINT(1)   NOT NULL DEFAULT 0 COMMENT '0 未读 / 1 已读',
    created_at  DATE         NULL,
    KEY idx_notice_read (read_flag, created_at)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COMMENT '站内信（保养提醒推送）';

-- ---------- uav_battery：电池 5 态 ----------
USE uav_battery;

ALTER TABLE battery
    ADD COLUMN scrap_reason     VARCHAR(255) NULL COMMENT '报废原因',
    ADD COLUMN scrap_applied_at DATE         NULL COMMENT '报废申请日期',
    ADD COLUMN scrap_approver   VARCHAR(32)  NULL COMMENT '报废审批人',
    ADD COLUMN scrapped_at      DATE         NULL COMMENT '报废销账日期',
    ADD COLUMN note             VARCHAR(255) NULL COMMENT '处理备注',
    MODIFY COLUMN status VARCHAR(16) NULL DEFAULT '在库'
        COMMENT '在库/在用/建议停用/报废审批中/已报废';

UPDATE battery SET status = '在库' WHERE status IS NULL OR status = '';

-- ---------- uav_flight：飞行记录 5 态 ----------
USE uav_flight;

ALTER TABLE flight_record
    ADD COLUMN note VARCHAR(500) NULL COMMENT '导入行号/解析错误/审核意见',
    MODIFY COLUMN status VARCHAR(16) NULL DEFAULT '待审核'
        COMMENT '解析中/待补录/待审核/已驳回/已累计';

UPDATE flight_record SET status = '已驳回' WHERE status = '驳回';

-- ---------- uav_archive：故障 5 态 + 保单 6 态 ----------
USE uav_archive;

ALTER TABLE fault_record
    ADD COLUMN status        VARCHAR(16)  NOT NULL DEFAULT '待确认'
        COMMENT '待确认/已确认/已关联/已闭环/已忽略',
    ADD COLUMN work_order_no VARCHAR(32)  NULL COMMENT '关联工单号',
    ADD COLUMN note          VARCHAR(255) NULL COMMENT '处理说明';

UPDATE fault_record SET status = '已闭环' WHERE repair_hours IS NOT NULL AND status = '待确认';

ALTER TABLE policy
    MODIFY COLUMN status VARCHAR(16) NULL DEFAULT '有效'
        COMMENT '待生效/有效/临期/过期/续保中/已失效';

-- ---------- uav_cost：台账 5 态 + 评估 5 态 ----------
USE uav_cost;

ALTER TABLE cost_record
    ADD COLUMN status VARCHAR(16)  NOT NULL DEFAULT '已归集'
        COMMENT '待归集/已归集/待调整/已调整/已锁定',
    ADD COLUMN note   VARCHAR(255) NULL COMMENT '调整/锁定备注';

ALTER TABLE fleet_assessment
    ADD COLUMN status VARCHAR(16) NOT NULL DEFAULT '已评分'
        COMMENT '待评估/评估中/已评分/已生成建议/已导出';

-- ---------- uav_inventory：备件 5 态 ----------
USE uav_inventory;

ALTER TABLE part
    ADD COLUMN status VARCHAR(16) NOT NULL DEFAULT '在库可用'
        COMMENT '在库可用/预占中/已出库/补货中/已核销';

UPDATE part SET status = '补货中'
 WHERE reserved > 0 AND stock <= safety_stock;

-- ---------- uav_auth：无变化 ----------
-- ---------- uav_archive 无人机：新增"建档中"为状态取值，无需改列 ----------

-- ---------- UC01 四类部件登记（不新增表，drone 加一列） ----------
USE uav_archive;
ALTER TABLE drone ADD COLUMN parts_json VARCHAR(500) NULL COMMENT '四类部件登记（机架/动力/飞控/载荷 JSON）';

-- ---------- UC05 电池信息回写（不新增表，drone/battery 各加列） ----------
USE uav_archive;
ALTER TABLE drone
    ADD COLUMN battery_no  VARCHAR(32) NULL COMMENT '当前装机电池编号（电池服务回写）',
    ADD COLUMN battery_soh DOUBLE      NULL COMMENT '电池 SOH 快照（电池服务回写）';

USE uav_battery;
ALTER TABLE battery
    ADD COLUMN drone_code VARCHAR(32) NULL COMMENT '当前装机无人机编号';

-- UC01 建档备注
ALTER TABLE drone ADD COLUMN note VARCHAR(255) NULL COMMENT '建档备注（部件待补录提示）';

-- ---------- UC06 故障台账迁入维保库（与实验一/二/三的 UC06 归属一致） ----------
USE uav_maintenance;
CREATE TABLE IF NOT EXISTS fault_record (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    drone_code VARCHAR(32) NOT NULL,
    category VARCHAR(32), symptom VARCHAR(255), handling VARCHAR(255),
    occurred_at DATE, repeated BOOLEAN DEFAULT FALSE, repair_hours DOUBLE,
    status VARCHAR(16) DEFAULT '待确认', work_order_no VARCHAR(32), note VARCHAR(255)
) COMMENT '故障台账（原 uav_archive.fault_record）';
-- 历史数据迁移（如原表有数据）
-- INSERT INTO uav_maintenance.fault_record (drone_code,category,symptom,handling,occurred_at,repeated,repair_hours,status,work_order_no,note)
-- SELECT drone_code,category,symptom,handling,occurred_at,repeated,repair_hours,status,work_order_no,note FROM uav_archive.fault_record;

-- ---------- UC04/UC07 等补充字段（与实验类图属性对齐，不新增表） ----------
USE uav_archive;
ALTER TABLE drone ADD COLUMN dept VARCHAR(64) NULL COMMENT '归属部门';
ALTER TABLE drone ADD COLUMN commissioned_at DATE NULL COMMENT '启用日期';

USE uav_flight;
ALTER TABLE flight_record ADD COLUMN sortie_no VARCHAR(32) NULL COMMENT '架次号';
ALTER TABLE flight_record ADD COLUMN takeoff_place VARCHAR(64) NULL COMMENT '起降地点';
ALTER TABLE flight_record ADD COLUMN landing_place VARCHAR(64) NULL COMMENT '降落地点';

USE uav_maintenance;
ALTER TABLE maintenance_plan ADD COLUMN advance_days INT NULL COMMENT '提前量阈值(天)';
ALTER TABLE maintenance_plan ADD COLUMN advance_hours INT NULL COMMENT '提前量阈值(小时)';
ALTER TABLE maintenance_plan ADD COLUMN sorties_interval INT NULL COMMENT '架次间隔';

USE uav_battery;
ALTER TABLE battery ADD COLUMN purchase_date DATE NULL COMMENT '购入日期';

USE uav_inventory;
ALTER TABLE part ADD COLUMN location VARCHAR(32) NULL COMMENT '库位';

USE uav_cost;
ALTER TABLE fleet_assessment ADD COLUMN model_version VARCHAR(32) NULL COMMENT '模型版本';
ALTER TABLE fleet_assessment ADD COLUMN export_log VARCHAR(1000) NULL COMMENT '导出日志';
