package com.uav.maintenance.bean;

import java.util.List;

/** 故障分类：动力 / 飞控 / 载荷 / 机架 / 电气 / 其他 */
public final class FaultCategory {

    public static final String POWER = "动力";
    public static final String FLIGHT_CTRL = "飞控";
    public static final String PAYLOAD = "载荷";
    public static final String FRAME = "机架";
    public static final String ELECTRIC = "电气";
    public static final String OTHER = "其他";

    public static final List<String> ALL = List.of(POWER, FLIGHT_CTRL, PAYLOAD, FRAME, ELECTRIC, OTHER);

    private FaultCategory() {
    }

    public static void check(String category) {
        if (category == null || !ALL.contains(category)) {
            throw new IllegalArgumentException("故障分类只能是 " + ALL + " 之一，当前：" + category);
        }
    }
}
