package com.uav.maintenance.bean;

import java.util.List;
import java.util.Map;
import java.util.Set;

/** 故障记录状态机 */
public final class FaultStatus {

    public static final String PENDING = "待确认";
    public static final String CONFIRMED = "已确认";
    public static final String LINKED = "已关联";
    public static final String CLOSED = "已闭环";
    public static final String IGNORED = "已忽略";

    public static final List<String> ALL = List.of(PENDING, CONFIRMED, LINKED, CLOSED, IGNORED);

    public static final Map<String, Set<String>> TRANSITIONS = Map.of(
            PENDING, Set.of(CONFIRMED, IGNORED),
            CONFIRMED, Set.of(LINKED, IGNORED),
            LINKED, Set.of(CLOSED),
            CLOSED, Set.of(),
            IGNORED, Set.of()
    );

    private FaultStatus() {
    }

    public static boolean canTransit(String from, String to) {
        Set<String> next = TRANSITIONS.get(from);
        return next != null && next.contains(to);
    }

    public static void check(String from, String to) {
        if (!canTransit(from, to)) {
            throw new IllegalArgumentException("非法故障状态流转：" + from + " → " + to
                    + "（允许：" + TRANSITIONS.getOrDefault(from, Set.of()) + "）");
        }
    }
}
