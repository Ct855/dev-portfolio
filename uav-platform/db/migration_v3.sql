-- =============================================================
-- V3 迁移脚本：与实验一/二/三 对齐的两处结构变更（MySQL 部署形态）
-- 适用：已有 v1/v2 数据的 uav_* 库；H2 内存库无需执行（JPA ddl-auto=update 自动建）
-- 执行：mysql -u root -p < migration_v3.sql
-- =============================================================

-- ---------- UC09 备件出入库流水（实验一 表11 数据需求、实验三 图18「入库流水」对象节点） ----------
CREATE TABLE IF NOT EXISTS uav_inventory.stock_movement (
    id          BIGINT AUTO_INCREMENT PRIMARY KEY,
    part_no     VARCHAR(32)  NOT NULL COMMENT '件号',
    type        VARCHAR(16)  NOT NULL COMMENT '入库/预占/释放/出库/退库/核销',
    qty         INT          NULL     COMMENT '变动数量',
    ref_no      VARCHAR(32)  NULL     COMMENT '关联单号（工单/预占单/采购单）',
    note        VARCHAR(128) NULL     COMMENT '变动说明（变动后库存/预占快照）',
    created_at  DATE         NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ---------- UC04 配件更换明细：旧件去向（实验一 表6 规则2：报废/返修/留存） ----------
-- WorkOrder.lines 是 @Embeddable 集合，表名为 work_order_lines（Hibernate 默认命名）
ALTER TABLE uav_maintenance.work_order_lines
    ADD COLUMN old_part_disposal VARCHAR(16) NULL COMMENT '旧件去向：报废/返修/留存';
