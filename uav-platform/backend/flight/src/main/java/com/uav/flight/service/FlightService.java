package com.uav.flight.service;

import com.uav.flight.bean.FlightRecord;
import com.uav.flight.bean.FlightStatus;
import com.uav.flight.dao.FlightRepository;
import com.uav.flight.remote.ArchiveClient;
import com.uav.flight.remote.MaintenanceClient;
import feign.FeignException;
import org.springframework.stereotype.Service;

import java.time.LocalDate;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

@Service
public class FlightService {

    private final FlightRepository repo;
    private final ArchiveClient archiveClient;
    private final MaintenanceClient maintenanceClient;

    public FlightService(FlightRepository repo, ArchiveClient archiveClient,
                         MaintenanceClient maintenanceClient) {
        this.repo = repo;
        this.archiveClient = archiveClient;
        this.maintenanceClient = maintenanceClient;
    }

    public List<FlightRecord> list(String status) {
        return (status != null && !status.isBlank())
                ? repo.findByStatusOrderByFlightDateDesc(status)
                : repo.findAllByOrderByFlightDateDesc();
    }

    /** 提交飞行记录：Bean 校验（时长>0、架次≥1）+ 远程校验设备存在 */
    public FlightRecord submit(FlightRecord r) {
        if (r.getDroneCode() == null || r.getDroneCode().isBlank()) {
            throw new IllegalArgumentException("设备编号不能为空");
        }
        if (r.getHours() == null || r.getHours() <= 0) {
            throw new IllegalArgumentException("飞行时长必须大于 0");
        }
        if (r.getSorties() == null || r.getSorties() < 1) {
            throw new IllegalArgumentException("架次至少为 1");
        }
        if (r.getFlightDate() == null) r.setFlightDate(LocalDate.now());
        try {
            ArchiveClient.DroneView dv = archiveClient.drone(r.getDroneCode());
            if (dv == null) {
                throw new IllegalArgumentException("设备不存在：" + r.getDroneCode());
            }
            // 停飞/维修中/报废 的设备不允许提交飞行记录
            if (dv.status() != null && !"在用".equals(dv.status())) {
                throw new IllegalArgumentException("设备当前状态为「" + dv.status()
                        + "」，仅「在用」状态可提交飞行记录");
            }
        } catch (FeignException e) {
            throw new IllegalArgumentException("设备校验失败（档案服务）：" + e.contentUTF8());
        }
        r.setId(null);
        r.setStatus(FlightStatus.PENDING);
        return repo.save(r);
    }

    /** 导入飞控日志 */
    public Map<String, Object> importLog(String text) {
        if (text == null || text.isBlank()) {
            throw new IllegalArgumentException("日志内容为空");
        }
        int ok = 0, toFill = 0, lineNo = 0;
        List<Map<String, Object>> details = new ArrayList<>();
        for (String raw : text.split("\\r?\\n")) {
            lineNo++;
            String line = raw.trim();
            if (line.isEmpty() || line.startsWith("#")) {
                continue;
            }
            String[] p = line.split("[,，]");
            FlightRecord r = new FlightRecord();
            r.setStatus(FlightStatus.PARSING);
            StringBuilder err = new StringBuilder();
            try {
                if (p.length >= 1 && !p[0].isBlank()) r.setDroneCode(p[0].trim()); else err.append("缺设备编号；");
                if (p.length >= 2 && !p[1].isBlank()) r.setFlightDate(LocalDate.parse(p[1].trim())); else err.append("缺/错日期；");
                if (p.length >= 3 && !p[2].isBlank()) r.setMissionType(p[2].trim()); else r.setMissionType("巡检");
                if (p.length >= 4 && !p[3].isBlank()) {
                    double h = Double.parseDouble(p[3].trim());
                    if (h <= 0) err.append("时长必须>0；"); else r.setHours(h);
                } else err.append("缺飞行时长；");
                if (p.length >= 5 && !p[4].isBlank()) {
                    int s = Integer.parseInt(p[4].trim());
                    if (s < 1) err.append("架次必须≥1；"); else r.setSorties(s);
                } else err.append("缺架次；");
                if (p.length >= 6 && !p[5].isBlank()) r.setOperator(p[5].trim()); else r.setOperator("导入");
            } catch (RuntimeException ex) {
                err.append("字段解析异常(").append(ex.getMessage()).append(")；");
            }
            if (err.length() == 0) {
                // ，不能绕过）
                try {
                    ArchiveClient.DroneView dv = archiveClient.drone(r.getDroneCode());
                    if (dv == null) {
                        err.append("设备不存在；");
                    } else if (dv.status() != null && !"在用".equals(dv.status())) {
                        err.append("设备状态为「").append(dv.status()).append("」，不可累计；");
                    }
                } catch (FeignException e) {
                    if (e.status() == 400 || e.status() == 404) {
                        err.append("设备不存在；");
                    } else {
                        err.append("档案服务校验失败；");
                    }
                } catch (RuntimeException ex) {
                    err.append("档案服务校验失败；");
                }
            }
            if (err.length() == 0) {
                r.setStatus(FlightStatus.PENDING);
                r.setNote("日志导入（第 " + lineNo + " 行）");
                ok++;
            } else {
                r.setStatus(FlightStatus.TO_FILL);
                r.setNote("解析失败：" + err);
                toFill++;
            }
            repo.save(r);
            Map<String, Object> d = new LinkedHashMap<>();
            d.put("line", lineNo);
            d.put("status", r.getStatus());
            d.put("droneCode", r.getDroneCode());
            d.put("note", r.getNote());
            details.add(d);
        }
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("total", ok + toFill);
        m.put("pending", ok);
        m.put("toFill", toFill);
        m.put("details", details);
        m.put("message", "导入完成：待审核 " + ok + " 条，待补录 " + toFill + " 条");
        return m;
    }

    /** 补录/修正后重新提交：待补录、已驳回 → 待审核 */
    public FlightRecord resubmit(Long id, FlightRecord patch) {
        FlightRecord r = repo.findById(id)
                .orElseThrow(() -> new IllegalArgumentException("无此记录 #" + id));
        if (!FlightStatus.TO_FILL.equals(r.getStatus()) && !FlightStatus.REJECTED.equals(r.getStatus())) {
            throw new IllegalArgumentException("该记录状态为「" + r.getStatus() + "」，仅待补录/已驳回可补录重提");
        }
        FlightStatus.check(r.getStatus(), FlightStatus.PENDING);
        if (patch.getDroneCode() != null && !patch.getDroneCode().isBlank()) r.setDroneCode(patch.getDroneCode());
        if (patch.getFlightDate() != null) r.setFlightDate(patch.getFlightDate());
        if (patch.getMissionType() != null && !patch.getMissionType().isBlank()) r.setMissionType(patch.getMissionType());
        if (patch.getHours() != null && patch.getHours() > 0) r.setHours(patch.getHours());
        if (patch.getSorties() != null && patch.getSorties() >= 1) r.setSorties(patch.getSorties());
        if (patch.getOperator() != null && !patch.getOperator().isBlank()) r.setOperator(patch.getOperator());
        if (r.getHours() == null || r.getHours() <= 0 || r.getSorties() == null || r.getSorties() < 1) {
            throw new IllegalArgumentException("补录未完成：飞行时长必须>0、架次必须≥1");
        }
        r.setStatus(FlightStatus.PENDING);
        r.setNote(appendNote(r.getNote(), "已补录重提"));
        return repo.save(r);
    }

    /** 审核飞行记录：通过 → 已累计 → 回写档案累计（跨服务）→ 通知维保重算（跨服务） 驳回 → */
    /** 回滚迁移：已累计 → 待审核（撤销档案累计，需管理员说明） */
    public Map<String, Object> rollback(Long id, String reason) {
        FlightRecord r = repo.findById(id)
                .orElseThrow(() -> new IllegalArgumentException("无此飞行记录 #" + id));
        FlightStatus.check(r.getStatus(), FlightStatus.PENDING);
        try {
            archiveClient.rollbackAccumulation(r.getDroneCode(),
                    r.getHours() == null ? 0 : r.getHours(),
                    r.getSorties() == null ? 0 : r.getSorties());
        } catch (RuntimeException e) {
            throw new IllegalArgumentException("档案累计回退失败：" + e.getMessage());
        }
        r.setStatus(FlightStatus.PENDING);
        r.setNote((r.getNote() == null || r.getNote().isBlank() ? "" : r.getNote() + "；")
                + "管理员回滚：" + (reason == null || reason.isBlank() ? "数据修正" : reason));
        FlightRecord saved = repo.save(r);
        Map<String, Object> m = new java.util.LinkedHashMap<>();
        m.put("record", saved);
        m.put("message", "已回滚为待审核，档案累计已扣减");
        return m;
    }

    public Map<String, Object> audit(Long id, boolean approved) {
        FlightRecord r = repo.findById(id)
                .orElseThrow(() -> new IllegalArgumentException("无此记录 #" + id));
        if (!FlightStatus.PENDING.equals(r.getStatus())) {
            throw new IllegalArgumentException("该记录状态为「" + r.getStatus() + "」，不能审核");
        }

        List<String> notes = new ArrayList<>();
        if (!approved) {
            FlightStatus.check(r.getStatus(), FlightStatus.REJECTED);
            r.setStatus(FlightStatus.REJECTED);
            r.setNote(appendNote(r.getNote(), "审核驳回"));
            repo.save(r);
            notes.add("记录已驳回");
        } else {
            FlightStatus.check(r.getStatus(), FlightStatus.ACCUMULATED);
            r.setStatus(FlightStatus.ACCUMULATED);
            repo.save(r);

            try {
                archiveClient.accumulation(r.getDroneCode(), r.getHours(), r.getSorties());
                notes.add("已回写档案累计（+" + r.getHours() + "h +" + r.getSorties() + "架次）");
            } catch (FeignException e) {
                notes.add("档案服务回写失败：" + e.contentUTF8());
            }
            try {
                maintenanceClient.recalc(r.getDroneCode());
                notes.add("已通知维保计划服务重算保养余量");
            } catch (FeignException e) {
                notes.add("维保服务通知失败：" + e.contentUTF8());
            }
            r.setNote(appendNote(r.getNote(), String.join("；", notes)));
            repo.save(r);
        }

        Map<String, Object> m = new LinkedHashMap<>();
        m.put("record", r);
        m.put("notes", notes);
        return m;
    }

    private String appendNote(String note, String add) {
        return (note == null || note.isBlank()) ? add : note + "；" + add;
    }
}
