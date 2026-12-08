package com.uav.cost.config;

import com.uav.cost.bean.CostRecord;
import com.uav.cost.dao.CostRecordRepository;
import org.springframework.boot.CommandLineRunner;
import org.springframework.stereotype.Component;

import java.math.BigDecimal;
import java.time.LocalDate;

@Component
public class DataSeeder implements CommandLineRunner {

    private final CostRecordRepository repo;

    public DataSeeder(CostRecordRepository repo) {
        this.repo = repo;
    }

    @Override
    public void run(String... args) {
        if (repo.count() > 0) return;
    }

    private CostRecord cost(String droneCode, String type, BigDecimal amount, int monthsAgo, String source) {
        CostRecord c = new CostRecord();
        c.setDroneCode(droneCode);
        c.setType(type);
        c.setAmount(amount);
        c.setOccurredAt(LocalDate.now().minusMonths(monthsAgo));
        c.setSourceOrder(source);
        c.setStatus("已归集");
        return c;
    }
}
