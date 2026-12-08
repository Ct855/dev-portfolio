package com.uav.inventory.bean;

import java.util.List;
import java.util.Map;
import java.util.Set;

/** 备件状态机 */
public final class PartStatus {

    public static final String IN_STOCK = "在库可用";
    public static final String RESERVED = "预占中";
    public static final String OUTBOUND = "已出库";
    public static final String RESTOCKING = "补货中";
    public static final String WRITTEN_OFF = "已核销";

    public static final List<String> ALL = List.of(IN_STOCK, RESERVED, OUTBOUND, RESTOCKING, WRITTEN_OFF);

    public static final Map<String, Set<String>> TRANSITIONS = Map.of(
            IN_STOCK, Set.of(RESERVED, RESTOCKING),
            RESERVED, Set.of(OUTBOUND, IN_STOCK, RESTOCKING),
            OUTBOUND, Set.of(WRITTEN_OFF, IN_STOCK),
            RESTOCKING, Set.of(IN_STOCK),
            WRITTEN_OFF, Set.of()
    );

    private PartStatus() {
    }

    public static boolean canTransit(String from, String to) {
        Set<String> next = TRANSITIONS.get(from);
        return next != null && next.contains(to);
    }

    public static String next(String current, String target) {
        return canTransit(current, target) ? target : current;
    }
}
