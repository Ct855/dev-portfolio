package com.uav.cost.bean;

import java.util.List;
import java.util.Map;
import java.util.Set;

/** 费用台账与健康度评估的状态机 */
public final class CostStatus {

    public static final List<String> LEDGER_ALL = List.of("待归集", "已归集", "待调整", "已调整", "已锁定");

    public static final Map<String, Set<String>> LEDGER = Map.of(
            "待归集", Set.of("已归集"),
            "已归集", Set.of("待调整", "已锁定"),
            "待调整", Set.of("已调整"),
            "已调整", Set.of("已锁定", "已归集"),
            "已锁定", Set.of()
    );

    public static final List<String> ASSESS_ALL = List.of("待评估", "评估中", "已评分", "已生成建议", "已导出");

    public static final Map<String, Set<String>> ASSESS = Map.of(
            "待评估", Set.of("评估中"),
            "评估中", Set.of("已评分"),
            "已评分", Set.of("已生成建议", "已导出"),
            "已生成建议", Set.of("已导出"),
            "已导出", Set.of()
    );

    private CostStatus() {
    }

    public static void checkLedger(String from, String to) {
        Set<String> next = LEDGER.get(from);
        if (next == null || !next.contains(to)) {
            throw new IllegalArgumentException("非法台账状态流转：" + from + " → " + to
                    + "（允许：" + LEDGER.getOrDefault(from, Set.of()) + "）");
        }
    }

    public static void checkAssess(String from, String to) {
        Set<String> next = ASSESS.get(from);
        if (next == null || !next.contains(to)) {
            throw new IllegalArgumentException("非法评估状态流转：" + from + " → " + to
                    + "（允许：" + ASSESS.getOrDefault(from, Set.of()) + "）");
        }
    }
}
