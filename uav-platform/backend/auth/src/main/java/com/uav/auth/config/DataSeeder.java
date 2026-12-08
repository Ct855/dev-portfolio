package com.uav.auth.config;

import com.uav.auth.bean.SysUser;
import com.uav.auth.dao.UserRepository;
import org.springframework.boot.CommandLineRunner;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.stereotype.Component;

import java.time.LocalDateTime;

/** 演示账号：首次启动注入（admin 管理员 / operator 机务人员） */
@Component
public class DataSeeder implements CommandLineRunner {

    private final UserRepository repo;
    private final BCryptPasswordEncoder encoder = new BCryptPasswordEncoder();

    public DataSeeder(UserRepository repo) {
        this.repo = repo;
    }

    @Override
    public void run(String... args) {
        if (repo.count() > 0) {
            return;
        }
        // ，仅功能权限不同）
        repo.save(new SysUser(null, "admin", encoder.encode("admin123"), "系统管理员",
                "ADMIN", "启用", "13800000001", "admin@uav.local", LocalDateTime.now(), null));
        repo.save(new SysUser(null, "fleet", encoder.encode("fleet123"), "李强",
                "FLEET", "启用", "13800000003", "fleet@uav.local", LocalDateTime.now(), null));
        repo.save(new SysUser(null, "engineer", encoder.encode("eng123"), "王磊",
                "ENGINEER", "启用", "13800000004", "engineer@uav.local", LocalDateTime.now(), null));
        repo.save(new SysUser(null, "operator", encoder.encode("op123456"), "张伟",
                "OPERATOR", "启用", "13800000002", "zhangwei@uav.local", LocalDateTime.now(), null));
        repo.save(new SysUser(null, "battery", encoder.encode("bat123456"), "赵敏",
                "BATTERY", "启用", "13800000005", "battery@uav.local", LocalDateTime.now(), null));
    }
}
