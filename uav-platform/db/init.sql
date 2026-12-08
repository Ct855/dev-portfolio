-- 微服务各自独立数据库（database per service）
CREATE DATABASE IF NOT EXISTS uav_auth        DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE DATABASE IF NOT EXISTS uav_archive      DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE DATABASE IF NOT EXISTS uav_flight       DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE DATABASE IF NOT EXISTS uav_maintenance  DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE DATABASE IF NOT EXISTS uav_battery      DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE DATABASE IF NOT EXISTS uav_inventory    DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE DATABASE IF NOT EXISTS uav_cost         DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

GRANT ALL PRIVILEGES ON uav_auth.*        TO 'uav'@'%';
GRANT ALL PRIVILEGES ON uav_archive.*     TO 'uav'@'%';
GRANT ALL PRIVILEGES ON uav_flight.*      TO 'uav'@'%';
GRANT ALL PRIVILEGES ON uav_maintenance.* TO 'uav'@'%';
GRANT ALL PRIVILEGES ON uav_battery.*     TO 'uav'@'%';
GRANT ALL PRIVILEGES ON uav_inventory.*   TO 'uav'@'%';
GRANT ALL PRIVILEGES ON uav_cost.*        TO 'uav'@'%';
FLUSH PRIVILEGES;
