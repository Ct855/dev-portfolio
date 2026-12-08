package com.uav.battery.bean;

import java.util.List;
import java.util.Map;
import java.util.Set;

/** 电池状态机 */
public final class BatteryStatus {

    public static final String IN_STOCK = "在库";
    public static final String IN_USE = "在用";
    public static final String SUGGEST_STOP = "建议停用";
    public static final String SCRAP_APPLYING = "报废审批中";
    public static final String SCRAPPED = "已报废";

    public static final List<String> ALL = List.of(IN_STOCK, IN_USE, SUGGEST_STOP, SCRAP_APPLYING, SCRAPPED);

    public static final Map<String, Set<String>> TRANSITIONS = Map.of(
            IN_STOCK, Set.of(IN_USE, SUGGEST_STOP, SCRAP_APPLYING),
            IN_USE, Set.of(IN_STOCK, SUGGEST_STOP, SCRAP_APPLYING),
            SUGGEST_STOP, Set.of(IN_STOCK, IN_USE, SCRAP_APPLYING),
            SCRAP_APPLYING, Set.of(SCRAPPED, SUGGEST_STOP),
            SCRAPPED, Set.of()
    );

    private BatteryStatus() {
    }

    public static boolean canTransit(String from, String to) {
        Set<String> next = TRANSITIONS.get(from);
        return next != null && next.contains(to);
    }

    public static void check(String from, String to) {
        if (!canTransit(from, to)) {
            throw new IllegalArgumentException("非法电池状态流转：" + from + " → " + to
                    + "（允许：" + TRANSITIONS.getOrDefault(from, Set.of()) + "）");
        }
    }
}
