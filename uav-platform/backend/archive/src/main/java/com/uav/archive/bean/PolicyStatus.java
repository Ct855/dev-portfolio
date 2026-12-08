package com.uav.archive.bean;

import java.util.List;
import java.util.Map;
import java.util.Set;

/** 保单状态机 */
public final class PolicyStatus {

    public static final String PENDING = "待生效";
    public static final String VALID = "有效";
    public static final String NEAR = "临期";
    public static final String EXPIRED = "过期";
    public static final String RENEWING = "续保中";
    public static final String INVALID = "已失效";

    public static final List<String> ALL = List.of(PENDING, VALID, NEAR, EXPIRED, RENEWING, INVALID);

    public static final Map<String, Set<String>> TRANSITIONS = Map.of(
            PENDING, Set.of(VALID, INVALID),
            VALID, Set.of(NEAR, EXPIRED, INVALID),
            NEAR, Set.of(EXPIRED, RENEWING, VALID),
            EXPIRED, Set.of(RENEWING, INVALID),
            RENEWING, Set.of(VALID, INVALID),
            INVALID, Set.of()
    );

    private PolicyStatus() {
    }

    public static boolean canTransit(String from, String to) {
        Set<String> next = TRANSITIONS.get(from);
        return next != null && next.contains(to);
    }
}
