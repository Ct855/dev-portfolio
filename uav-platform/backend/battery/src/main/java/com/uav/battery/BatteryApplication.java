package com.uav.battery;

import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.cloud.openfeign.EnableFeignClients;

@SpringBootApplication
@EnableFeignClients
public class BatteryApplication {

    public static void main(String[] args) {
        SpringApplication.run(BatteryApplication.class, args);
    }
}
