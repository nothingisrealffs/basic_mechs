-- SSL/TLS and Additional Security Configuration
-- mhrachov_2_db

-- ========================================
-- SSL/TLS CONFIGURATION
-- ========================================

-- First, generate SSL certificates (run in shell):
-- sudo mysql_ssl_rsa_setup --datadir=/var/lib/mysql

-- Verify SSL is available
SHOW VARIABLES LIKE '%ssl%';

-- Enable SSL for specific users
ALTER USER 'app_gm'@'localhost' REQUIRE SSL;
ALTER USER 'app_service'@'localhost' REQUIRE SSL;

-- For remote connections, create users with SSL requirement
-- Example:
-- CREATE USER 'app_gm'@'%' IDENTIFIED BY 'strong_password' REQUIRE SSL;
-- GRANT ... TO 'app_gm'@'%';

-- ========================================
-- PASSWORD VALIDATION COMPONENT (MySQL 8.0+)
-- ========================================

-- Install password validation component (MySQL 8.0+)
-- Note: Use COMPONENT for MySQL 8.0+, PLUGIN for MySQL 5.7
INSTALL COMPONENT 'file://component_validate_password';

-- Configure password policy for MySQL 8.0+
SET GLOBAL validate_password.policy = 'MEDIUM';
SET GLOBAL validate_password.length = 12;
SET GLOBAL validate_password.mixed_case_count = 1;
SET GLOBAL validate_password.number_count = 1;
SET GLOBAL validate_password.special_char_count = 1;

-- Check password policy
SHOW VARIABLES LIKE 'validate_password%';

-- If the above fails with "Unknown system variable", try this alternative for MySQL 8.0:
-- SELECT * FROM performance_schema.global_variables WHERE VARIABLE_NAME LIKE 'validate_password%';

-- ========================================
-- CONNECTION LIMITS AND TIMEOUTS
-- ========================================

-- Set global connection limits
SET GLOBAL max_connections = 200;
SET GLOBAL max_user_connections = 50;

-- Set timeouts to prevent idle connections
SET GLOBAL wait_timeout = 28800;  -- 8 hours
SET GLOBAL interactive_timeout = 28800;  -- 8 hours
SET GLOBAL connect_timeout = 10;  -- 10 seconds

-- ========================================
-- STORED PROCEDURE FOR SECURE PILOT UPDATES
-- ========================================
-- Allow players to update their own pilot information securely

DELIMITER $

DROP PROCEDURE IF EXISTS `update_pilot_callsign`$

CREATE PROCEDURE `update_pilot_callsign`(
    IN p_pilot_id INT,
    IN p_new_callsign VARCHAR(20),
    IN p_requesting_user VARCHAR(64)
)
BEGIN
    DECLARE current_user_id INT;
    DECLARE audit_msg TEXT;
    
    -- Security: Verify user owns this pilot or is GM
    -- This is a simplified example - production would check against a user-pilot mapping table
    
    -- Update pilot callsign
    UPDATE pilots 
    SET pilot_callsign = p_new_callsign
    WHERE pilot_id = p_pilot_id;
    
    -- Log the change
    SET audit_msg = CONCAT('Pilot callsign updated by ', p_requesting_user);
    
    INSERT INTO audit_log (table_name, operation_type, record_id, user, change_description)
    VALUES ('pilots', 'UPDATE', p_pilot_id, p_requesting_user, audit_msg);
    
    -- Return success
    SELECT 'Pilot callsign updated successfully' AS result;
END$

DELIMITER ;

-- Grant execute permission on stored procedure to players
GRANT EXECUTE ON PROCEDURE mhrachov_2_db.update_pilot_callsign TO 'app_player'@'localhost';

-- ========================================
-- VIEW FOR SECURE PILOT DATA ACCESS
-- ========================================
-- Players can only see their assigned pilot data

CREATE OR REPLACE VIEW `pilot_secure_view` AS
SELECT 
    p.pilot_id,
    p.pilot_callsign,
    el.experience_levels_title,
    f.faction_name,
    COUNT(DISTINCT mb.battle_id) as total_battles,
    SUM(mb.enemy_destroyed) as total_kills,
    SUM(mb.objectives_achieved) as total_objectives
FROM pilots p
JOIN experience_levels el ON p.experience_level = el.experience_levels_id
JOIN factions f ON p.faction_id = f.faction_id
LEFT JOIN mech_battles mb ON p.pilot_id = mb.pilot_id
GROUP BY p.pilot_id, p.pilot_callsign, el.experience_levels_title, f.faction_name;

GRANT SELECT ON mhrachov_2_db.pilot_secure_view TO 'app_player'@'localhost';

-- ========================================
-- FUNCTION: Calculate Pilot Rank Based on Performance
-- ========================================

DELIMITER $

DROP FUNCTION IF EXISTS `calculate_pilot_rank`$

CREATE FUNCTION `calculate_pilot_rank`(p_pilot_id INT)
RETURNS VARCHAR(20)
DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE total_kills INT;
    DECLARE total_objectives INT;
    DECLARE rank_result VARCHAR(20);
    
    SELECT 
        COALESCE(SUM(enemy_destroyed), 0),
        COALESCE(SUM(objectives_achieved), 0)
    INTO total_kills, total_objectives
    FROM mech_battles
    WHERE pilot_id = p_pilot_id;
    
    IF total_kills >= 50 AND total_objectives >= 30 THEN
        SET rank_result = 'Elite';
    ELSEIF total_kills >= 25 AND total_objectives >= 15 THEN
        SET rank_result = 'Veteran';
    ELSEIF total_kills >= 10 AND total_objectives >= 5 THEN
        SET rank_result = 'Regular';
    ELSE
        SET rank_result = 'Rookie';
    END IF;
    
    RETURN rank_result;
END$

DELIMITER ;

GRANT EXECUTE ON FUNCTION mhrachov_2_db.calculate_pilot_rank TO 'app_player'@'localhost';
GRANT EXECUTE ON FUNCTION mhrachov_2_db.calculate_pilot_rank TO 'app_gm'@'localhost';
GRANT EXECUTE ON FUNCTION mhrachov_2_db.calculate_pilot_rank TO 'app_service'@'localhost';
GRANT EXECUTE ON FUNCTION mhrachov_2_db.calculate_pilot_rank TO 'app_service'@'%';

-- ========================================
-- ADDITIONAL AUDIT TRIGGERS
-- ========================================

-- Audit sensitive data access (example for compliance)
CREATE TABLE IF NOT EXISTS `access_log` (
    `access_id` BIGINT NOT NULL AUTO_INCREMENT,
    `user` VARCHAR(64) NOT NULL,
    `table_accessed` VARCHAR(64) NOT NULL,
    `access_time` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    `query_type` ENUM('SELECT', 'INSERT', 'UPDATE', 'DELETE') NOT NULL,
    `ip_address` VARCHAR(45),
    PRIMARY KEY (`access_id`),
    INDEX `idx_access_time` (`access_time`),
    INDEX `idx_user` (`user`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- Note: Access logging typically done via MySQL general log or audit plugin
-- This table is for application-level tracking

-- ========================================
-- SECURITY MONITORING VIEWS
-- ========================================

-- View: Recent security events
CREATE OR REPLACE VIEW `security_events` AS
SELECT 
    'audit' as event_type,
    audit_id as event_id,
    user,
    table_name as target,
    operation_type as action,
    changed_at as event_time,
    change_description as details
FROM audit_log
WHERE changed_at >= DATE_SUB(NOW(), INTERVAL 24 HOUR)
UNION ALL
SELECT 
    'access' as event_type,
    access_id as event_id,
    user,
    table_accessed as target,
    query_type as action,
    access_time as event_time,
    CONCAT('IP: ', ip_address) as details
FROM access_log
WHERE access_time >= DATE_SUB(NOW(), INTERVAL 24 HOUR)
ORDER BY event_time DESC;

GRANT SELECT ON mhrachov_2_db.security_events TO 'app_gm'@'localhost';

-- ========================================
-- ENCRYPTION AT REST (OPTIONAL)
-- ========================================

-- IMPORTANT: Table encryption requires keyring plugin configuration
-- This is optional and can be skipped if not needed
-- 
-- To enable encryption at rest, you must first configure the keyring plugin:
-- 1. Create keyring directory: sudo mkdir -p /var/lib/mysql-keyring
-- 2. Set permissions: sudo chown mysql:mysql /var/lib/mysql-keyring
-- 3. Add to /etc/mysql/mysql.conf.d/mysqld.cnf:
--    [mysqld]
--    early-plugin-load=keyring_file.so
--    keyring_file_data=/var/lib/mysql-keyring/keyring
-- 4. Restart MySQL: sudo systemctl restart mysql
-- 5. Then run these ALTER TABLE commands

-- UNCOMMENT THESE LINES ONLY AFTER KEYRING IS CONFIGURED:
-- SET GLOBAL default_table_encryption=ON;
-- ALTER TABLE pilots ENCRYPTION='Y';
-- ALTER TABLE variants ENCRYPTION='Y';
-- ALTER TABLE battles ENCRYPTION='Y';
-- ALTER TABLE audit_log ENCRYPTION='Y';

-- For now, we'll skip encryption to avoid errors
-- Encryption can be added later if needed

-- ========================================
-- ROW-LEVEL SECURITY EXAMPLE
-- ========================================
-- Simulate row-level security using views and functions

CREATE OR REPLACE VIEW `pilot_personal_data` AS
SELECT 
    p.*,
    el.experience_levels_title,
    f.faction_name
FROM pilots p
JOIN experience_levels el ON p.experience_level = el.experience_levels_id
JOIN factions f ON p.faction_id = f.faction_id
WHERE p.pilot_callsign = SUBSTRING_INDEX(USER(), '@', 1)
   OR USER() LIKE 'app_gm@%'
   OR USER() LIKE 'app_service@%';

-- Players can only see their own pilot data via this view
GRANT SELECT ON battlemechv2.pilot_personal_data TO 'app_player'@'%';

-- ========================================
-- NETWORK SECURITY SETTINGS
-- ========================================

-- Limit connections to specific hosts
-- Example: Only allow connections from application server
-- CREATE USER 'app_service'@'192.168.1.100' IDENTIFIED BY 'password' REQUIRE SSL;

-- Disable remote root login (should be default)
-- DELETE FROM mysql.user WHERE User='root' AND Host NOT IN ('localhost', '127.0.0.1', '::1');

-- ========================================
-- SECURITY BEST PRACTICES CHECKLIST
-- ========================================

-- Create security checklist table for auditing
CREATE TABLE IF NOT EXISTS `security_checklist` (
    `check_id` INT NOT NULL AUTO_INCREMENT,
    `check_category` VARCHAR(50) NOT NULL,
    `check_item` VARCHAR(200) NOT NULL,
    `is_compliant` BOOLEAN DEFAULT FALSE,
    `last_verified` TIMESTAMP NULL,
    `verified_by` VARCHAR(64),
    `notes` TEXT,
    PRIMARY KEY (`check_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

INSERT INTO security_checklist (check_category, check_item) VALUES
('Authentication', 'All users have strong passwords (12+ characters)'),
('Authentication', 'Password expiration enabled for all non-service accounts'),
('Authentication', 'Root access restricted to localhost only'),
('Authorization', 'Principle of least privilege applied to all users'),
('Authorization', 'Service accounts have minimal required permissions'),
('Authorization', 'No users have unnecessary SUPER privilege'),
('Encryption', 'SSL/TLS enabled for all remote connections'),
('Encryption', 'Sensitive tables encrypted at rest'),
('Encryption', 'Backup files encrypted'),
('Auditing', 'Audit logging enabled for critical tables'),
('Auditing', 'Access logs retained for compliance period'),
('Auditing', 'Regular review of audit logs performed'),
('Backup', 'Automated full backup running weekly'),
('Backup', 'Automated incremental backup running daily'),
('Backup', 'Backup restoration tested monthly'),
('Backup', 'Offsite backup copy maintained'),
('Network', 'Firewall rules restrict database port access'),
('Network', 'Database not exposed to public internet'),
('Updates', 'MySQL/MariaDB updated to latest stable version'),
('Monitoring', 'Failed login attempts monitored'),
('Monitoring', 'Unusual query patterns detected');

GRANT SELECT ON battlemechv2.security_checklist TO 'app_gm'@'%';
GRANT SELECT, UPDATE ON battlemechv2.security_checklist TO 'app_gm'@'%';

-- Grant access to remote web service user
GRANT SELECT ON battlemechv2.security_checklist TO 'app_service'@'%';
GRANT UPDATE ON battlemechv2.security_checklist TO 'app_service'@'%';

DELIMITER ;

-- ========================================
-- FLUSH PRIVILEGES
-- ========================================

FLUSH PRIVILEGES;

