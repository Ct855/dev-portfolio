package com.uav.archive.bean;

import java.util.List;
import java.util.Map;
import java.util.Set;

/** 无人机档案状态机 */
public final class DroneStatus {

    public static final String DRAFT = "建档中";
    public static final String IN_USE = "在用";
    public static final String GROUNDED = "停飞";
    public static final String REPAIRING = "维修中";
    public static final String SCRAPPED = "报废";

    public static final List<String> ALL = List.of(DRAFT, IN_USE, GROUNDED, REPAIRING, SCRAPPED);

    private static final Map<String, Set<String>> TRANSITIONS = Map.of(
            DRAFT, Set.of(IN_USE, SCRAPPED),
            IN_USE, Set.of(GROUNDED, REPAIRING, SCRAPPED),
            GROUNDED, Set.of(IN_USE, REPAIRING, SCRAPPED),
            REPAIRING, Set.of(IN_USE, GROUNDED, SCRAPPED),
            SCRAPPED, Set.of()
    );

    private DroneStatus() {
    }

    public static void check(String from, String to) {
        if (from != null && from.equals(to)) {
            return;   // 同一状态重复设置：视为无变化，避免每日定时任务反复报错
        }
        if (SCRAPPED.equals(from)) {
            throw new IllegalArgumentException("报废状态不可逆，禁止再变更");
        }
        Set<String> next = TRANSITIONS.get(from);
        if (next == null || !next.contains(to)) {
            throw new IllegalArgumentException("非法状态流转：" + from + " → " + to
                    + "（允许：" + TRANSITIONS.getOrDefault(from, Set.of()) + "）");
        }
    }
}