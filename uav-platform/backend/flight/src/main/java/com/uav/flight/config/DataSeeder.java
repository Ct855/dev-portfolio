package com.uav.flight.config;

import com.uav.flight.bean.FlightRecord;
import com.uav.flight.dao.FlightRepository;
import org.springframework.boot.CommandLineRunner;
import org.springframework.stereotype.Component;

import java.time.LocalDate;

@Component
public class DataSeeder implements CommandLineRunner {

    private final FlightRepository repo;

    public DataSeeder(FlightRepository repo) {
        this.repo = repo;
    }

    @Override
    public void run(String... args) {
        if (repo.count() > 0) return;
        repo.save(rec("UAV-001", 3, "巡检", 3.5, 4, "张三", "待审核"));
        repo.save(rec("UAV-002", 5, "航测", 2.0, 2, "李四", "已累计"));
        repo.save(rec("UAV-001", 10, "巡检", 4.5, 5, "张三", "已累计"));
    }

    private FlightRecord rec(String droneCode, int daysAgo, String mission, double hours, int sorties, String op, String status) {
        FlightRecord r = new FlightRecord();
        r.setDroneCode(droneCode);
        r.setFlightDate(LocalDate.now().minusDays(daysAgo));
        r.setMissionType(mission);
        r.setHours(hours);
        r.setSorties(sorties);
        r.setOperator(op);
        r.setStatus(status);
        return r;
    }}
