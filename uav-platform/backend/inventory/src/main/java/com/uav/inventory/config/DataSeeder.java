package com.uav.inventory.config;

import com.uav.inventory.bean.Part;
import com.uav.inventory.dao.PartRepository;
import org.springframework.boot.CommandLineRunner;
import org.springframework.stereotype.Component;

import java.math.BigDecimal;

@Component
public class DataSeeder implements CommandLineRunner {

    private final PartRepository partRepo;

    public DataSeeder(PartRepository partRepo) {
        this.partRepo = partRepo;
    }

    @Override
    public void run(String... args) {
        if (partRepo.count() > 0) return;
        partRepo.save(part("P-001", "螺旋桨（对）", "消耗件", 50, 20, 180));
        partRepo.save(part("P-002", "电机", "周转件", 20, 8, 1600));
        partRepo.save(part("P-003", "电池包 TB60", "时控件", 10, 4, 3600));
        partRepo.save(part("P-004", "飞控模块", "周转件", 6, 2, 8800));
        partRepo.save(part("P-005", "GPS 模块", "周转件", 8, 3, 2500));
    }

    private Part part(String partNo, String name, String category, int stock, int safety, int price) {
        Part p = new Part();
        p.setPartNo(partNo);
        p.setName(name);
        p.setCategory(category);
        p.setStock(stock);
        p.setSafetyStock(safety);
        p.setReserved(0);
        p.setUnitPrice(BigDecimal.valueOf(price));
        p.setStatus("在库可用");
        return p;
    }}

