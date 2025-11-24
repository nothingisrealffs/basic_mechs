-- mhrachov_2_db

-- ========================================
-- TRIGGERS
-- ========================================

-- Trigger: repairs finished
DELIMITER $$
CREATE TRIGGER `tr_repairs_finished` AFTER UPDATE ON `repairs` FOR EACH ROW 
BEGIN
  IF NEW.time_to_finish = 0 THEN
    INSERT INTO finished_repairs(repair_id) VALUES (NEW.repair_id);
  END IF;
END
$$
DELIMITER ;

-- Trigger: variants must have weapons (UPDATED for 3NF)
DELIMITER $$
CREATE TRIGGER `needs_guns` AFTER INSERT ON `variants` FOR EACH ROW 
BEGIN
  DECLARE weapon_count INT;
  
  -- Check if variant has any weapons
  SELECT COUNT(*) INTO weapon_count 
  FROM variant_weapons 
  WHERE variant_id = NEW.variant_id;
  
  IF weapon_count = 0 THEN
    SIGNAL SQLSTATE '45000'
    SET MESSAGE_TEXT = 'No Weapons Added - Variant must have at least one weapon';
  END IF;
END
$$
DELIMITER ;

-- ========================================
-- VIEWS
-- ========================================

-- View: unused_mechs (UPDATED for 3NF)
-- Shows mech variants that have never been used in battle
CREATE OR REPLACE VIEW `unused_mechs` AS 
SELECT 
  m.mech_name AS `Mech Name`,
  v.variant_name AS `Variant Name`,
  v.variant_weight AS `Tonnage`,
  GROUP_CONCAT(wt.weapon_name ORDER BY vw.weapon_slot SEPARATOR ', ') AS `Weapons`,
  SUM(wt.base_damage) AS `Total Damage`
FROM 
  variants v
  JOIN mechs m ON v.mech_name = m.mech_id
  LEFT JOIN variant_weapons vw ON v.variant_id = vw.variant_id
  LEFT JOIN weapon_types wt ON vw.weapon_type_id = wt.weapon_type_id
WHERE 
  NOT EXISTS (
    SELECT 1 
    FROM mech_battles mb
    WHERE v.variant_id = mb.variant_id 
    LIMIT 1
  )
GROUP BY v.variant_id, m.mech_name, v.variant_name, v.variant_weight;

-- View: view_variant_details (UPDATED for 3NF)
-- Comprehensive variant information including mech name, faction, and weapons
CREATE OR REPLACE VIEW `view_variant_details` AS 
SELECT 
  v.variant_id,
  v.variant_name,
  m.mech_name,
  f.faction_name,
  v.variant_weight,
  r.role_name,
  GROUP_CONCAT(wt.weapon_name ORDER BY vw.weapon_slot SEPARATOR ', ') AS weapons,
  SUM(wt.base_damage) AS total_damage,
  SUM(wt.heat_generation) AS total_heat
FROM 
  variants v
  JOIN mechs m ON v.mech_name = m.mech_id
  JOIN factions f ON v.faction_id = f.faction_id
  LEFT JOIN roles r ON v.variant_role = r.role_id
  LEFT JOIN variant_weapons vw ON v.variant_id = vw.variant_id
  LEFT JOIN weapon_types wt ON vw.weapon_type_id = wt.weapon_type_id
GROUP BY 
  v.variant_id, v.variant_name, m.mech_name, f.faction_name, 
  v.variant_weight, r.role_name;

-- NEW View: recent_audit_activity
-- Shows recent changes for quick monitoring
CREATE OR REPLACE VIEW `recent_audit_activity` AS
SELECT 
  audit_id,
  table_name,
  operation_type,
  user,
  changed_at,
  change_description
FROM audit_log
WHERE changed_at >= DATE_SUB(NOW(), INTERVAL 7 DAY)
ORDER BY changed_at DESC
LIMIT 100;

-- NEW View: weapon_usage_stats
-- Statistics about weapon usage across all variants
CREATE OR REPLACE VIEW `weapon_usage_stats` AS
SELECT 
  wt.weapon_name,
  wt.weapon_category,
  wt.base_damage,
  wt.heat_generation,
  COUNT(vw.variant_id) AS times_used,
  COUNT(DISTINCT vw.variant_id) AS variants_using
FROM 
  weapon_types wt
  LEFT JOIN variant_weapons vw ON wt.weapon_type_id = vw.weapon_type_id
GROUP BY 
  wt.weapon_type_id, wt.weapon_name, wt.weapon_category, 
  wt.base_damage, wt.heat_generation
ORDER BY 
  times_used DESC;

-- NEW View: variant_weapons_detailed
-- Detailed view of all weapons on each variant with slot information
CREATE OR REPLACE VIEW `variant_weapons_detailed` AS
SELECT 
  v.variant_id,
  v.variant_name,
  m.mech_name,
  vw.weapon_slot,
  wt.weapon_name,
  wt.weapon_category,
  wt.base_damage,
  wt.heat_generation
FROM 
  variants v
  JOIN mechs m ON v.mech_name = m.mech_id
  JOIN variant_weapons vw ON v.variant_id = vw.variant_id
  JOIN weapon_types wt ON vw.weapon_type_id = wt.weapon_type_id
ORDER BY 
  v.variant_id, vw.weapon_slot;

COMMIT;