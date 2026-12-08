package com.uav.maintenance.bean;

import java.util.List;
import java.util.Map;
import java.util.Set;

/** 维修工单状态机 */
public final class WorkOrderStatus {

    public static final String PENDING = "待处理";
    public static final String PENDING_APPROVAL = "待审批";
    public static final String REPAIRING = "维修中";
    public static final String INSPECTING = "检验中";
    public static final String PENDING_OUT = "待出库";
    public static final String CLOSED = "已关闭";
    public static final String COMPLETED = "已完成";
    public static final String CANCELED = "已作废";

    public static final List<String> ALL = List.of(
            PENDING, PENDING_APPROVAL, REPAIRING, INSPECTING, PENDING_OUT, CLOSED, COMPLETED, CANCELED);

    public static final List<String> OPEN = List.of(
            PENDING, PENDING_APPROVAL, REPAIRING, INSPECTING, PENDING_OUT, CLOSED);

    public static final List<String> CANCELABLE = List.of(
            PENDING, PENDING_APPROVAL, REPAIRING, INSPECTING, PENDING_OUT);

    public static final List<String> COST_SETTLED = List.of(CLOSED, COMPLETED);

    /** 合法流转表：状态 → 允许的下一状态 */
    public static final Map<String, Set<String>> TRANSITIONS = Map.of(
            PENDING, Set.of(PENDING_APPROVAL, REPAIRING, CANCELED),
            PENDING_APPROVAL, Set.of(REPAIRING, CANCELED),
            REPAIRING, Set.of(INSPECTING, CANCELED),
            INSPECTING, Set.of(REPAIRING, PENDING_OUT, CANCELED),
            PENDING_OUT, Set.of(CLOSED, CANCELED),
            CLOSED, Set.of(COMPLETED),
            COMPLETED, Set.of(),
            CANCELED, Set.of()
    );

    private WorkOrderStatus() {
    }

    public static boolean canTransit(String from, String to) {
        Set<String> next = TRANSITIONS.get(from);
        return next != null && next.contains(to);
    }

    public static void check(String from, String to) {
        if (!canTransit(from, to)) {
            throw new IllegalArgumentException(
                    "非法状态流转：" + from + " → " + to + "（允许：" + TRANSITIONS.getOrDefault(from, Set.of()) + "）");
        }
    }

    public static boolean isOpen(String status) {
        return OPEN.contains(status);
    }
}
