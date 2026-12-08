package com.uav.inventory.service;

import com.uav.inventory.bean.Part;
import com.uav.inventory.bean.PartStatus;
import com.uav.inventory.bean.ReserveLine;
import com.uav.inventory.bean.ReserveRecord;
import com.uav.inventory.bean.StockMovement;
import com.uav.inventory.dao.PartRepository;
import com.uav.inventory.dao.StockMovementRepository;
import com.uav.inventory.dao.ReserveRecordRepository;
import com.uav.inventory.remote.MaintenanceClient;
import feign.FeignException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

@Service
public class InventoryService {

    private final PartRepository partRepo;
    private final ReserveRecordRepository reserveRepo;
    private final StockMovementRepository movementRepo;
    private final MaintenanceClient maintenanceClient;

    public InventoryService(PartRepository partRepo, ReserveRecordRepository reserveRepo,
                            StockMovementRepository movementRepo,
                            MaintenanceClient maintenanceClient) {
        this.partRepo = partRepo;
        this.reserveRepo = reserveRepo;
        this.movementRepo = movementRepo;
        this.maintenanceClient = maintenanceClient;
    }

    public List<Part> listParts() {
        return partRepo.findAllByOrderByPartNo();
    }

    public List<StockMovement> listMovements(String partNo) {
        return (partNo == null || partNo.isBlank())
                ? movementRepo.findAllByOrderByCreatedAtDescIdDesc()
                : movementRepo.findByPartNoOrderByCreatedAtDescIdDesc(partNo.trim());
    }

    public List<ReserveRecord> listReserves() {
        return reserveRepo.findAllByOrderByCreatedAtDesc();
    }

    /** 按工单号查预占单状态（供工单侧出库前/失败后核对） */
    public Map<String, Object> reserveInfo(String orderNo) {
        ReserveRecord rr = getReserve(orderNo);
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("orderNo", rr.getOrderNo());
        m.put("reserveNo", rr.getReserveNo());
        m.put("status", rr.getStatus());
        m.put("amount", rr.getAmount() == null ? BigDecimal.ZERO : rr.getAmount());
        m.put("advice", rr.getAdvice());
        return m;
    }

    /** 预占配件：清单为空时远程查询工单配件需求（跨服务）→ 校验可用量（Bean）→ 可用量↓预占量 */
    public Map<String, Object> reserve(String orderNo, List<LineReq> lines) {
        if (orderNo == null || orderNo.isBlank()) throw new IllegalArgumentException("工单号不能为空");
        if (reserveRepo.findByOrderNo(orderNo).isPresent()) {
            throw new IllegalArgumentException("该工单已有预占单：" + orderNo);
        }
        // 跨服务：远程查询工单与配件需求
        if (lines == null || lines.isEmpty()) {
            try {
                MaintenanceClient.Requirements rq = maintenanceClient.requirements(orderNo);
                lines = rq.lines() == null ? List.of()
                        : rq.lines().stream().map(l -> new LineReq(l.partNo(), l.qty())).toList();
            } catch (FeignException e) {
                throw new IllegalArgumentException("远程查询工单配件需求失败：" + e.contentUTF8());
            }
        }
        if (lines.isEmpty()) throw new IllegalArgumentException("工单无配件需求，无需预占");

        // Bean 校验：可用量 ≥ 需求量
        List<String> shortages = new ArrayList<>();
        for (LineReq l : lines) {
            Part p = partRepo.findByPartNo(l.partNo())
                    .orElseThrow(() -> new IllegalArgumentException("无此配件：" + l.partNo()));
            int avail = p.getStock() - p.getReserved();
            if (l.qty() > avail) {
                shortages.add(p.getName() + "(" + l.partNo() + ") 需 " + l.qty() + " 件，可用 " + avail + " 件");
                p.setRestockAdvice("缺件登记：建议补货 " + (l.qty() - avail + p.getSafetyStock()) + " 件");
                p.setStatus(PartStatus.RESTOCKING);
                partRepo.save(p);
            }
        }
        if (!shortages.isEmpty()) {
            Map<String, Object> m = new LinkedHashMap<>();
            m.put("ok", false);
            m.put("orderNo", orderNo);
            m.put("shortages", shortages);
            m.put("advice", "需求超出可用量，已做缺件登记并生成补货建议");
            return m;
        }

        // 可用量↓ 预占量↑（预占阶段不扣库存）
        for (LineReq l : lines) {
            Part p = partRepo.findByPartNo(l.partNo()).orElseThrow();
            p.setReserved(p.getReserved() + l.qty());
            p.setStatus(PartStatus.RESERVED);
            partRepo.save(p);
            move(p.getPartNo(), "预占", l.qty(), orderNo, "预占后可用量=" + (p.getStock() - p.getReserved()));
        }
        ReserveRecord rr = new ReserveRecord();
        rr.setOrderNo(orderNo);
        rr.setReserveNo(String.format("RS%05d", reserveRepo.count() + 1));
        rr.setStatus("已预占");
        rr.setCreatedAt(LocalDate.now());
        rr.setLines(lines.stream().map(l -> new ReserveLine(l.partNo(), l.qty())).toList());
        reserveRepo.save(rr);

        Map<String, Object> m = new LinkedHashMap<>();
        m.put("ok", true);
        m.put("reserveNo", rr.getReserveNo());
        m.put("status", "已预占");
        return m;
    }

    /** 配件出库（预占转出库）：库存↓预占↓，生成出库金额 */
    @Transactional
    public Map<String, Object> dispatch(String orderNo) {
        ReserveRecord rr = getReserve(orderNo);
        // 幂等：库存侧已直接出库过，重复调用只回执，不再扣减库存
        if ("已出库".equals(rr.getStatus())) {
            Map<String, Object> m = new LinkedHashMap<>();
            m.put("ok", true);
            m.put("reserveNo", rr.getReserveNo());
            m.put("status", "已出库");
            m.put("amount", rr.getAmount() == null ? BigDecimal.ZERO : rr.getAmount());
            m.put("advice", "该预占单此前已出库（幂等确认，未重复扣减库存）");
            m.put("alreadyOut", true);
            return m;
        }
        if (!"已预占".equals(rr.getStatus())) {
            throw new IllegalArgumentException("预占单状态为「" + rr.getStatus() + "」，不能出库");
        }
        BigDecimal amount = BigDecimal.ZERO;
        String advice = "";
        for (ReserveLine l : rr.getLines()) {
            Part p = partRepo.findByPartNo(l.getPartNo())
                    .orElseThrow(() -> new IllegalArgumentException("无此配件：" + l.getPartNo()));
            p.setStock(p.getStock() - l.getQty());
            p.setStatus(PartStatus.OUTBOUND);
            p.setReserved(p.getReserved() - l.getQty());
            if (p.getStock() < p.getSafetyStock()) {
                p.setRestockAdvice("低于安全库存（剩 " + p.getStock() + " 件），建议补货 "
                        + (p.getSafetyStock() - p.getStock()) + " 件");
                advice = p.getName() + " " + p.getRestockAdvice();
                p.setStatus(PartStatus.RESTOCKING);
            }
            amount = amount.add(p.getUnitPrice().multiply(BigDecimal.valueOf(l.getQty())));
            partRepo.save(p);
            move(p.getPartNo(), "出库", l.getQty(), orderNo, "出库后库存=" + p.getStock());
        }
        rr.setStatus("已出库");
        rr.setAmount(amount);
        // 通知维保服务：工单从「待出库」推进到「已关闭」
        try {
            maintenanceClient.outboundSync(orderNo, amount, "BATTERY");
        } catch (RuntimeException e) {
            // 回调失败不影响库存结果，工单侧仍可手工出库（幂等）
        }
        rr.setAdvice(advice);
        reserveRepo.save(rr);

        Map<String, Object> m = new LinkedHashMap<>();
        m.put("ok", true);
        m.put("reserveNo", rr.getReserveNo());
        m.put("status", "已出库");
        m.put("amount", amount);
        m.put("advice", advice);
        return m;
    }

    @Transactional
    public Map<String, Object> release(String orderNo) {
        ReserveRecord rr = getReserve(orderNo);
        if (!"已预占".equals(rr.getStatus())) {
            throw new IllegalArgumentException("预占单状态为「" + rr.getStatus() + "」，不能释放");
        }
        for (ReserveLine l : rr.getLines()) {
            Part p = partRepo.findByPartNo(l.getPartNo()).orElseThrow();
            p.setReserved(Math.max(0, p.getReserved() - l.getQty()));
            if (p.getReserved() == 0) {
                p.setStatus(PartStatus.IN_STOCK);
            }
            partRepo.save(p);
            move(p.getPartNo(), "释放", l.getQty(), orderNo, "释放预占");
        }
        rr.setStatus("已释放");
        reserveRepo.save(rr);
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("ok", true);
        m.put("reserveNo", rr.getReserveNo());
        m.put("status", "已释放");
        return m;
    }

    /** 补货入库：补货中 → 在库可用（低于安全库存时自动进入补货中） */
    @Transactional
    public Part restock(String partNo, int qty) {
        if (qty < 1) throw new IllegalArgumentException("补货数量至少为 1");
        Part p = partRepo.findByPartNo(partNo)
                .orElseThrow(() -> new IllegalArgumentException("无此配件：" + partNo));
        if (PartStatus.WRITTEN_OFF.equals(p.getStatus())) {
            throw new IllegalArgumentException("已核销配件不可补货");
        }
        p.setStock(p.getStock() + qty);
        if (p.getStock() >= p.getSafetyStock()) {
            p.setStatus(PartStatus.IN_STOCK);
            p.setRestockAdvice(null);
        }
        Part savedRestock = partRepo.save(p);
        move(partNo, "入库", qty, "补货入库", "入库后库存=" + savedRestock.getStock());
        return savedRestock;
    }

    /** 回滚迁移：已出库 → 在库可用（退库，数量回补） */
    @Transactional
    public Part returnToStock(String partNo, int qty) {
        Part p = partRepo.findByPartNo(partNo)
                .orElseThrow(() -> new IllegalArgumentException("无此配件：" + partNo));
        if (qty < 0) throw new IllegalArgumentException("退库数量不能为负");
        if (!PartStatus.canTransit(p.getStatus(), PartStatus.IN_STOCK)) {
            throw new IllegalArgumentException("当前状态不可退库：" + p.getStatus());
        }
        p.setStatus(PartStatus.IN_STOCK);
        if (qty > 0) p.setStock((p.getStock() == null ? 0 : p.getStock()) + qty);
        p.setRestockAdvice("退库 " + qty + " 件，已回补库存");
        Part savedReturn = partRepo.save(p);
        move(partNo, "退库", qty, "退库", "退库后库存=" + savedReturn.getStock());
        return savedReturn;
    }

    /** 核销：已出库 → 已核销（报废/损耗销账） */
    @Transactional
    public Part writeOff(String partNo, String reason) {
        Part p = partRepo.findByPartNo(partNo)
                .orElseThrow(() -> new IllegalArgumentException("无此配件：" + partNo));
        if (!PartStatus.OUTBOUND.equals(p.getStatus())) {
            throw new IllegalArgumentException("仅「已出库」的配件可核销，当前状态：" + p.getStatus());
        }
        p.setStatus(PartStatus.WRITTEN_OFF);
        p.setRestockAdvice(null);
        Part savedWriteOff = partRepo.save(p);
        move(partNo, "核销", 0, reason == null || reason.isBlank() ? "核销" : reason,
                "核销销账：数量已在出库时扣减，本条仅记录状态与原因");
        return savedWriteOff;
    }

    /** 记一条库存流水 */
    private void move(String partNo, String type, int qty, String refNo, String note) {
        StockMovement mv = new StockMovement();
        mv.setPartNo(partNo);
        mv.setType(type);
        mv.setQty(qty);
        mv.setRefNo(refNo);
        mv.setNote(note);
        mv.setCreatedAt(LocalDate.now());
        movementRepo.save(mv);
    }

    private ReserveRecord getReserve(String orderNo) {
        return reserveRepo.findByOrderNo(orderNo)
                .orElseThrow(() -> new IllegalArgumentException("无此预占单（工单号）：" + orderNo));
    }

    public record LineReq(String partNo, int qty) {}
}




