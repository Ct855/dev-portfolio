package com.uav.maintenance.bean;

import java.util.List;
import java.util.Map;
import java.util.Set;

/** 保养计划状态机 */
public final class PlanStatus {

    public static final String CALCULATING = "计算中";
    public static final String NORMAL = "正常";
    public static final String NEAR = "临期";
    public static final String OVERDUE = "逾期";
    public static final String DEFERRED = "已延期";
    public static final String CONFIRMED = "已确认";
    public static final String TO_ORDER = "已转工单";
    public static final String DONE = "已完成";

    public static final List<String> ALL = List.of(
            CALCULATING, NORMAL, NEAR, OVERDUE, DEFERRED, CONFIRMED, TO_ORDER, DONE);

    public static final Map<String, Set<String>> TRANSITIONS = Map.of(
            CALCULATING, Set.of(NORMAL, NEAR, OVERDUE),
            NORMAL, Set.of(NEAR, OVERDUE),
            NEAR, Set.of(OVERDUE, CONFIRMED, DEFERRED, TO_ORDER),
            OVERDUE, Set.of(CONFIRMED, DEFERRED, TO_ORDER),
            CONFIRMED, Set.of(TO_ORDER, DEFERRED, DONE),
            DEFERRED, Set.of(NEAR, OVERDUE, DONE, TO_ORDER),
            TO_ORDER, Set.of(DONE),
            DONE, Set.of(NORMAL)
    );

    private PlanStatus() {
    }

    public static boolean canTransit(String from, String to) {
        Set<String> next = TRANSITIONS.get(from);
        return next != null && next.contains(to);
    }

    public static void check(String from, String to) {
        if (!canTransit(from, to)) {
            throw new IllegalArgumentException("非法保养计划状态流转：" + from + " → " + to
                    + "（允许：" + TRANSITIONS.getOrDefault(from, Set.of()) + "）");
        }
    }

    /** 提醒级别 → 状态 */
    public static String ofRemindLevel(String level) {
        if (NEAR.equals(level)) return NEAR;
        if (OVERDUE.equals(level)) return OVERDUE;
        return NORMAL;
    }
}
