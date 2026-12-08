package com.uav.auth.bean;

import jakarta.persistence.*;
import lombok.AllArgsConstructor;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.time.LocalDateTime;

@Data
@NoArgsConstructor
@AllArgsConstructor
@Entity
@Table(name = "sys_user")
public class SysUser {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(nullable = false, unique = true, length = 32)
    private String username;

    @Column(nullable = false, length = 100)
    private String password;

    @Column(length = 32)
    private String realName;

    /** 角色：ADMIN 系统管理员 / USER 机务人员 */
    @Column(nullable = false, length = 16)
    private String role = "USER";

    /** 账号状态：启用 / 停用（停用后不可登录） */
    @Column(length = 16)
    private String status = "启用";

    @Column(length = 20)
    private String phone;

    @Column(length = 64)
    private String email;

    private LocalDateTime createdAt;

    private LocalDateTime lastLoginAt;
}
