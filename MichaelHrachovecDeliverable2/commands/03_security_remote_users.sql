-- Database Security: Users, Roles, and Permissions (REMOTE ACCESS VERSION)
-- mhrachov_2_db
-- Run this script as root/admin user
-- This version includes remote access for Docker container

SET SQL_MODE = "NO_AUTO_VALUE_ON_ZERO";
SET AUTOCOMMIT = 0;
START TRANSACTION;

-- ========================================
-- CREATE LOCAL DATABASE USERS
-- ========================================

-- Application GM User (Game Master - Full Campaign Management)
CREATE USER IF NOT EXISTS 'app_gm'@'localhost' 
IDENTIFIED BY 'GM_Str0ng_P@ss_2024!';

-- Application Player User (Player - Limited Access)
CREATE USER IF NOT EXISTS 'app_player'@'localhost' 
IDENTIFIED BY 'Player_Secure_P@ss_2024!';

-- Application Read-Only User (Observer/Analytics)
CREATE USER IF NOT EXISTS 'app_readonly'@'localhost' 
IDENTIFIED BY 'ReadOnly_P@ss_2024!';

-- Database Administrator (Backup/Restore Operations)
CREATE USER IF NOT EXISTS 'dba_backup'@'localhost' 
IDENTIFIED BY 'Backup_Secure_P@ss_2024!';

-- ========================================
-- CREATE REMOTE DATABASE USERS (FOR DOCKER)
-- ========================================


CREATE USER IF NOT EXISTS 'app_service'@'192.168.1.%' 
IDENTIFIED BY 'WebApp_Secure_P@ss_2024!' 
REQUIRE SSL;


-- ========================================
-- GRANT PRIVILEGES - GAME MASTER (GM)
-- ========================================

GRANT SELECT, INSERT, UPDATE, DELETE ON mhrachov_2_db.battles TO 'app_gm'@'localhost';
GRANT SELECT, INSERT, UPDATE, DELETE ON mhrachov_2_db.mech_battles TO 'app_gm'@'localhost';
GRANT SELECT, INSERT, UPDATE, DELETE ON mhrachov_2_db.pilots TO 'app_gm'@'localhost';
GRANT SELECT, INSERT, UPDATE, DELETE ON mhrachov_2_db.variants TO 'app_gm'@'localhost';
GRANT SELECT, INSERT, UPDATE, DELETE ON mhrachov_2_db.variant_weapons TO 'app_gm'@'localhost';
GRANT SELECT, INSERT, UPDATE, DELETE ON mhrachov_2_db.repairs TO 'app_gm'@'localhost';
GRANT SELECT, INSERT, UPDATE, DELETE ON mhrachov_2_db.finished_repairs TO 'app_gm'@'localhost';

-- Reference data: SELECT only
GRANT SELECT ON mhrachov_2_db.mechs TO 'app_gm'@'localhost';
GRANT SELECT ON mhrachov_2_db.factions TO 'app_gm'@'localhost';
GRANT SELECT ON mhrachov_2_db.mission_types TO 'app_gm'@'localhost';
GRANT SELECT ON mhrachov_2_db.experience_levels TO 'app_gm'@'localhost';
GRANT SELECT ON mhrachov_2_db.roles TO 'app_gm'@'localhost';
GRANT SELECT ON mhrachov_2_db.weights TO 'app_gm'@'localhost';
GRANT SELECT ON mhrachov_2_db.weapon_types TO 'app_gm'@'localhost';

-- Views access
GRANT SELECT ON mhrachov_2_db.view_variant_details TO 'app_gm'@'localhost';
GRANT SELECT ON mhrachov_2_db.unused_mechs TO 'app_gm'@'localhost';
GRANT SELECT ON mhrachov_2_db.weapon_usage_stats TO 'app_gm'@'localhost';
GRANT SELECT ON mhrachov_2_db.variant_weapons_detailed TO 'app_gm'@'localhost';

-- ========================================
-- GRANT PRIVILEGES - PLAYER
-- ========================================

GRANT SELECT ON mhrachov_2_db.battles TO 'app_player'@'localhost';
GRANT SELECT ON mhrachov_2_db.mech_battles TO 'app_player'@'localhost';
GRANT SELECT ON mhrachov_2_db.pilots TO 'app_player'@'localhost';
GRANT SELECT ON mhrachov_2_db.variants TO 'app_player'@'localhost';
GRANT SELECT ON mhrachov_2_db.variant_weapons TO 'app_player'@'localhost';
GRANT SELECT ON mhrachov_2_db.mechs TO 'app_player'@'localhost';
GRANT SELECT ON mhrachov_2_db.factions TO 'app_player'@'localhost';
GRANT SELECT ON mhrachov_2_db.mission_types TO 'app_player'@'localhost';
GRANT SELECT ON mhrachov_2_db.experience_levels TO 'app_player'@'localhost';
GRANT SELECT ON mhrachov_2_db.roles TO 'app_player'@'localhost';
GRANT SELECT ON mhrachov_2_db.weights TO 'app_player'@'localhost';
GRANT SELECT ON mhrachov_2_db.weapon_types TO 'app_player'@'localhost';
GRANT SELECT ON mhrachov_2_db.repairs TO 'app_player'@'localhost';
GRANT INSERT ON mhrachov_2_db.mech_battles TO 'app_player'@'localhost';

-- Views access
GRANT SELECT ON mhrachov_2_db.view_variant_details TO 'app_player'@'localhost';
GRANT SELECT ON mhrachov_2_db.unused_mechs TO 'app_player'@'localhost';
GRANT SELECT ON mhrachov_2_db.weapon_usage_stats TO 'app_player'@'localhost';
GRANT SELECT ON mhrachov_2_db.variant_weapons_detailed TO 'app_player'@'localhost';

-- ========================================
-- GRANT PRIVILEGES - READ-ONLY
-- ========================================

GRANT SELECT ON mhrachov_2_db.* TO 'app_readonly'@'localhost';

-- ========================================
-- GRANT PRIVILEGES - BACKUP USER
-- ========================================

GRANT SELECT, LOCK TABLES, SHOW VIEW, EVENT, TRIGGER 
ON mhrachov_2_db.* TO 'dba_backup'@'localhost';

GRANT PROCESS ON *.* TO 'dba_backup'@'localhost';
GRANT RELOAD ON *.* TO 'dba_backup'@'localhost';
GRANT REPLICATION CLIENT ON *.* TO 'dba_backup'@'localhost';

-- ========================================
-- GRANT PRIVILEGES - WEB SERVICE (REMOTE)
-- ========================================
-- These grants apply to the remote user (app_service@'%')

GRANT SELECT, INSERT, UPDATE ON mhrachov_2_db.battles TO 'app_service'@'%';
GRANT SELECT, INSERT, UPDATE ON mhrachov_2_db.mech_battles TO 'app_service'@'%';
GRANT SELECT, INSERT, UPDATE ON mhrachov_2_db.pilots TO 'app_service'@'%';
GRANT SELECT, INSERT, UPDATE ON mhrachov_2_db.variants TO 'app_service'@'%';
GRANT SELECT, INSERT, UPDATE ON mhrachov_2_db.variant_weapons TO 'app_service'@'%';
GRANT SELECT, INSERT, UPDATE ON mhrachov_2_db.repairs TO 'app_service'@'%';
GRANT SELECT ON mhrachov_2_db.finished_repairs TO 'app_service'@'%';

-- Reference data: SELECT only
GRANT SELECT ON mhrachov_2_db.mechs TO 'app_service'@'%';
GRANT SELECT ON mhrachov_2_db.factions TO 'app_service'@'%';
GRANT SELECT ON mhrachov_2_db.mission_types TO 'app_service'@'%';
GRANT SELECT ON mhrachov_2_db.experience_levels TO 'app_service'@'%';
GRANT SELECT ON mhrachov_2_db.roles TO 'app_service'@'%';
GRANT SELECT ON mhrachov_2_db.weights TO 'app_service'@'%';
GRANT SELECT ON mhrachov_2_db.weapon_types TO 'app_service'@'%';

-- Views access
GRANT SELECT ON mhrachov_2_db.view_variant_details TO 'app_service'@'%';
GRANT SELECT ON mhrachov_2_db.unused_mechs TO 'app_service'@'%';
GRANT SELECT ON mhrachov_2_db.weapon_usage_stats TO 'app_service'@'%';
GRANT SELECT ON mhrachov_2_db.variant_weapons_detailed TO 'app_service'@'%';

-- Audit log access
GRANT SELECT ON mhrachov_2_db.audit_log TO 'app_service'@'%';
GRANT INSERT ON mhrachov_2_db.audit_log TO 'app_service'@'%';


-- ========================================
-- CREATE AUDIT LOG TABLE
-- ========================================

CREATE TABLE IF NOT EXISTS `audit_log` (
  `audit_id` BIGINT NOT NULL AUTO_INCREMENT,
  `table_name` VARCHAR(64) NOT NULL,
  `operation_type` ENUM('INSERT', 'UPDATE', 'DELETE') NOT NULL,
  `record_id` INT NOT NULL,
  `user` VARCHAR(64) NOT NULL,
  `changed_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `old_values` JSON DEFAULT NULL,
  `new_values` JSON DEFAULT NULL,
  `change_description` TEXT,
  PRIMARY KEY (`audit_id`),
  INDEX `idx_table_operation` (`table_name`, `operation_type`),
  INDEX `idx_changed_at` (`changed_at`),
  INDEX `idx_user` (`user`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

GRANT SELECT ON mhrachov_2_db.audit_log TO 'app_gm'@'localhost';
GRANT INSERT ON mhrachov_2_db.audit_log TO 'app_service'@'%';

-- ========================================
-- AUDIT TRIGGERS (same as original)
-- ========================================

DELIMITER $

DROP TRIGGER IF EXISTS `audit_pilots_update`$
CREATE TRIGGER `audit_pilots_update` AFTER UPDATE ON `pilots`
FOR EACH ROW
BEGIN
  INSERT INTO audit_log (table_name, operation_type, record_id, user, old_values, new_values, change_description)
  VALUES (
    'pilots',
    'UPDATE',
    NEW.pilot_id,
    USER(),
    JSON_OBJECT(
      'pilot_callsign', OLD.pilot_callsign,
      'experience_level', OLD.experience_level,
      'faction_id', OLD.faction_id
    ),
    JSON_OBJECT(
      'pilot_callsign', NEW.pilot_callsign,
      'experience_level', NEW.experience_level,
      'faction_id', NEW.faction_id
    ),
    CONCAT('Pilot ', NEW.pilot_callsign, ' updated')
  );
END$

DROP TRIGGER IF EXISTS `audit_pilots_delete`$
CREATE TRIGGER `audit_pilots_delete` AFTER DELETE ON `pilots`
FOR EACH ROW
BEGIN
  INSERT INTO audit_log (table_name, operation_type, record_id, user, old_values, change_description)
  VALUES (
    'pilots',
    'DELETE',
    OLD.pilot_id,
    USER(),
    JSON_OBJECT(
      'pilot_callsign', OLD.pilot_callsign,
      'experience_level', OLD.experience_level,
      'faction_id', OLD.faction_id
    ),
    CONCAT('Pilot ', OLD.pilot_callsign, ' deleted')
  );
END$

DROP TRIGGER IF EXISTS `audit_variants_update`$
CREATE TRIGGER `audit_variants_update` AFTER UPDATE ON `variants`
FOR EACH ROW
BEGIN
  INSERT INTO audit_log (table_name, operation_type, record_id, user, old_values, new_values, change_description)
  VALUES (
    'variants',
    'UPDATE',
    NEW.variant_id,
    USER(),
    JSON_OBJECT(
      'variant_name', OLD.variant_name,
      'heat_sinks', OLD.heat_sinks,
      'variant_weight', OLD.variant_weight
    ),
    JSON_OBJECT(
      'variant_name', NEW.variant_name,
      'heat_sinks', NEW.heat_sinks,
      'variant_weight', NEW.variant_weight
    ),
    CONCAT('Variant ', NEW.variant_name, ' modified')
  );
END$

DROP TRIGGER IF EXISTS `audit_variants_delete`$
CREATE TRIGGER `audit_variants_delete` AFTER DELETE ON `variants`
FOR EACH ROW
BEGIN
  INSERT INTO audit_log (table_name, operation_type, record_id, user, old_values, change_description)
  VALUES (
    'variants',
    'DELETE',
    OLD.variant_id,
    USER(),
    JSON_OBJECT(
      'variant_name', OLD.variant_name,
      'variant_weight', OLD.variant_weight
    ),
    CONCAT('Variant ', OLD.variant_name, ' deleted')
  );
END$

DROP TRIGGER IF EXISTS `audit_battles_insert`$
CREATE TRIGGER `audit_battles_insert` AFTER INSERT ON `battles`
FOR EACH ROW
BEGIN
  INSERT INTO audit_log (table_name, operation_type, record_id, user, new_values, change_description)
  VALUES (
    'battles',
    'INSERT',
    NEW.battle_id,
    USER(),
    JSON_OBJECT(
      'mission_id', NEW.mission_id,
      'date', NEW.date,
      'mission_type', NEW.mission_type
    ),
    CONCAT('New battle created: ', NEW.mission_id)
  );
END$

DELIMITER ;

-- ========================================
-- PASSWORD POLICY AND SECURITY SETTINGS
-- ========================================

-- Set password expiration
ALTER USER 'app_gm'@'%' PASSWORD EXPIRE INTERVAL 90 DAY;
ALTER USER 'app_player'@'%' PASSWORD EXPIRE INTERVAL 90 DAY;
ALTER USER 'app_service'@'%' PASSWORD EXPIRE INTERVAL 180 DAY;

-- Set max connections per user
ALTER USER 'app_gm'@'%' WITH MAX_USER_CONNECTIONS 10;
ALTER USER 'app_player'@'%' WITH MAX_USER_CONNECTIONS 5;
ALTER USER 'app_service'@'%' WITH MAX_USER_CONNECTIONS 20;
ALTER USER 'dba_backup'@'%' WITH MAX_USER_CONNECTIONS 2;

-- ========================================
-- SECURITY VIEWS
-- ========================================


-- Create user_privileges_summary view for monitoring
CREATE OR REPLACE VIEW `user_privileges_summary` AS
SELECT 
  User,
  Host,
  Select_priv,
  Insert_priv,
  Update_priv,
  Delete_priv,
  Create_priv,
  Drop_priv
FROM mysql.user
WHERE User LIKE 'app_%' OR User LIKE 'dba_%';

-- Grant access to audit views (created in 05_triggers_views_3nf.sql)
GRANT SELECT ON battlemechv2.recent_audit_activity TO 'app_gm'@'%';
GRANT SELECT ON battlemechv2.recent_audit_activity TO 'app_service'@'%';

-- ========================================
-- FLUSH PRIVILEGES
-- ========================================

FLUSH PRIVILEGES;

COMMIT;

