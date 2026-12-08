package com.uav.flight.dao;

import com.uav.flight.bean.FlightRecord;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;

public interface FlightRepository extends JpaRepository<FlightRecord, Long> {

    List<FlightRecord> findAllByOrderByFlightDateDesc();

    List<FlightRecord> findByStatusOrderByFlightDateDesc(String status);

    List<FlightRecord> findByDroneCodeAndStatusOrderByFlightDateDesc(String droneCode, String status);
}
