package com.uav.flight.bean;

import java.util.List;
import java.util.Map;
import java.util.Set;

/** 飞行记录状态机 */
public final class FlightStatus {

    public static final String PARSING = "解析中";
    public static final String TO_FILL = "待补录";
    public static final String PENDING = "待审核";
    public static final String REJECTED = "已驳回";
    public static final String ACCUMULATED = "已累计";

    public static final List<String> ALL = List.of(PARSING, TO_FILL, PENDING, REJECTED, ACCUMULATED);

    public static final Map<String, Set<String>> TRANSITIONS = Map.of(
            PARSING, Set.of(PENDING, TO_FILL),
            TO_FILL, Set.of(PENDING),
            PENDING, Set.of(ACCUMULATED, REJECTED),
            REJECTED, Set.of(PENDING),
            ACCUMULATED, Set.of(PENDING)
    );

    private FlightStatus() {
    }

    public static boolean canTransit(String from, String to) {
        Set<String> next = TRANSITIONS.get(from);
        return next != null && next.contains(to);
    }

    public static void check(String from, String to) {
        if (!canTransit(from, to)) {
            throw new IllegalArgumentException("非法飞行记录状态流转：" + from + " → " + to
                    + "（允许：" + TRANSITIONS.getOrDefault(from, Set.of()) + "）");
        }
    }
}
