-- mhrachov_2_db


DELIMITER $$

-- ========================================
-- FUNCTION 1: Calculate Variant Damage Per Second (DPS)
-- ========================================
-- Calculates theoretical DPS based on weapons and heat capacity

DROP FUNCTION IF EXISTS `calculate_variant_dps`$$

CREATE FUNCTION `calculate_variant_dps`(p_variant_id INT)
RETURNS DECIMAL(10,2)
DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE total_damage DECIMAL(10,2);
    DECLARE total_heat INT;
    DECLARE heat_sinks INT;
    DECLARE sustainable_heat INT;
    DECLARE heat_ratio DECIMAL(5,2);
    DECLARE dps DECIMAL(10,2);
    
    -- Get variant heat sinks
    SELECT v.heat_sinks INTO heat_sinks
    FROM variants v
    WHERE v.variant_id = p_variant_id;
    
    -- Calculate total damage and heat from all weapons
    SELECT 
        COALESCE(SUM(wt.base_damage), 0),
        COALESCE(SUM(wt.heat_generation), 0)
    INTO total_damage, total_heat
    FROM variant_weapons vw
    JOIN weapon_types wt ON vw.weapon_type_id = wt.weapon_type_id
    WHERE vw.variant_id = p_variant_id;
    
    -- Heat sinks dissipate 1 heat per sink per second (simplified)
    SET sustainable_heat = heat_sinks;
    
    -- If we generate more heat than we can dissipate, reduce effective DPS
    IF total_heat > sustainable_heat THEN
        SET heat_ratio = sustainable_heat / total_heat;
        SET dps = total_damage * heat_ratio;
    ELSE
        SET dps = total_damage;
    END IF;
    
    RETURN dps;
END$$

-- ========================================
-- FUNCTION 2: Check Pilot Mech Compatibility
-- ========================================
-- Determines if a pilot's experience level allows them to pilot a mech

DROP FUNCTION IF EXISTS `can_pilot_mech`$$

CREATE FUNCTION `can_pilot_mech`(p_pilot_id INT, p_variant_id INT)
RETURNS VARCHAR(50)
DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE pilot_exp_level INT;
    DECLARE pilot_max_weight VARCHAR(20);
    DECLARE variant_weight INT;
    DECLARE weight_class VARCHAR(10);
    DECLARE result VARCHAR(50);
    
    -- Get pilot's experience level and max weight class
    SELECT p.experience_level, el.max_weight_class
    INTO pilot_exp_level, pilot_max_weight
    FROM pilots p
    JOIN experience_levels el ON p.experience_level = el.experience_levels_id
    WHERE p.pilot_id = p_pilot_id;
    
    -- Get variant weight
    SELECT v.variant_weight INTO variant_weight
    FROM variants v
    WHERE v.variant_id = p_variant_id;
    
    -- Determine weight class
    CASE
        WHEN variant_weight <= 35 THEN SET weight_class = 'Light';
        WHEN variant_weight <= 55 THEN SET weight_class = 'Medium';
        WHEN variant_weight <= 75 THEN SET weight_class = 'Heavy';
        ELSE SET weight_class = 'Assault';
    END CASE;
    
    -- Check compatibility
    CASE pilot_max_weight
        WHEN 'Light' THEN
            IF weight_class = 'Light' THEN SET result = 'COMPATIBLE';
            ELSE SET result = 'TOO HEAVY - Need more experience';
            END IF;
        WHEN 'Medium' THEN
            IF weight_class IN ('Light', 'Medium') THEN SET result = 'COMPATIBLE';
            ELSE SET result = 'TOO HEAVY - Need more experience';
            END IF;
        WHEN 'Heavy' THEN
            IF weight_class IN ('Light', 'Medium', 'Heavy') THEN SET result = 'COMPATIBLE';
            ELSE SET result = 'TOO HEAVY - Need more experience';
            END IF;
        WHEN 'Assault' THEN
            SET result = 'COMPATIBLE';
    END CASE;
    
    RETURN result;
END$$

-- ========================================
-- FUNCTION 3: Calculate Battle Efficiency Score
-- ========================================
-- Scores a pilot's performance in a specific battle

DROP FUNCTION IF EXISTS `calculate_battle_efficiency`$$

CREATE FUNCTION `calculate_battle_efficiency`(
    p_variant_id INT,
    p_battle_id INT,
    p_pilot_id INT
)
RETURNS DECIMAL(5,2)
DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE kills INT;
    DECLARE objectives INT;
    DECLARE efficiency DECIMAL(5,2);
    DECLARE mission_type_name VARCHAR(20);
    
    -- Get battle performance
    SELECT enemy_destroyed, objectives_achieved
    INTO kills, objectives
    FROM mech_battles
    WHERE variant_id = p_variant_id 
      AND battle_id = p_battle_id 
      AND pilot_id = p_pilot_id;
    
    -- Get mission type
    SELECT mt.mission_type INTO mission_type_name
    FROM battles b
    JOIN mission_types mt ON b.mission_type = mt.mission_type_id
    WHERE b.battle_id = p_battle_id;
    
    -- Calculate efficiency based on mission type
    CASE mission_type_name
        WHEN 'Exterminate' THEN
            -- Kills matter most
            SET efficiency = (kills * 10) + (objectives * 2);
        WHEN 'CTF' THEN
            -- Objectives matter most
            SET efficiency = (objectives * 15) + (kills * 3);
        WHEN 'Base Assault' THEN
            -- Balanced
            SET efficiency = (kills * 7) + (objectives * 7);
        WHEN 'Tag' THEN
            -- Objectives critical, kills secondary
            SET efficiency = (objectives * 20) + (kills * 1);
        WHEN 'Strike' THEN
            -- Mixed approach
            SET efficiency = (kills * 8) + (objectives * 8);
        ELSE
            -- Default balanced
            SET efficiency = (kills * 5) + (objectives * 5);
    END CASE;
    
    RETURN efficiency;
END$$

-- ========================================
-- FUNCTION 4: Calculate Mech Repair Cost
-- ========================================
-- Estimates repair cost based on tonnage and damage

DROP FUNCTION IF EXISTS `estimate_repair_cost`$$

CREATE FUNCTION `estimate_repair_cost`(
    p_variant_id INT,
    p_damage_percent INT
)
RETURNS INT
DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE variant_weight INT;
    DECLARE base_cost INT;
    DECLARE damage_multiplier DECIMAL(3,2);
    DECLARE total_cost INT;
    
    -- Get variant weight
    SELECT variant_weight INTO variant_weight
    FROM variants
    WHERE variant_id = p_variant_id;
    
    -- Base cost: 1000 C-Bills per ton
    SET base_cost = variant_weight * 1000;
    
    -- Damage multiplier (0-100%)
    SET damage_multiplier = p_damage_percent / 100.0;
    
    -- Calculate total cost
    SET total_cost = ROUND(base_cost * damage_multiplier);
    
    RETURN total_cost;
END$$

-- ========================================
-- FUNCTION 5: Get Faction Tech Rating
-- ========================================
-- Determines how advanced a faction's technology is based on their variants

DROP FUNCTION IF EXISTS `get_faction_tech_rating`$$

CREATE FUNCTION `get_faction_tech_rating`(p_faction_id INT)
RETURNS VARCHAR(20)
DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE avg_heat_sinks DECIMAL(5,2);
    DECLARE pct_jump_jets DECIMAL(5,2);
    DECLARE avg_weapons DECIMAL(5,2);
    DECLARE tech_score INT;
    DECLARE rating VARCHAR(20);
    
    -- Calculate technology metrics
    SELECT 
        AVG(v.heat_sinks),
        (SUM(CASE WHEN v.jump_jets = 1 THEN 1 ELSE 0 END) * 100.0 / COUNT(*)),
        AVG((SELECT COUNT(*) FROM variant_weapons vw WHERE vw.variant_id = v.variant_id))
    INTO avg_heat_sinks, pct_jump_jets, avg_weapons
    FROM variants v
    WHERE v.faction_id = p_faction_id;
    
    -- Calculate tech score
    SET tech_score = (avg_heat_sinks * 5) + pct_jump_jets + (avg_weapons * 10);
    
    -- Assign rating
    CASE
        WHEN tech_score >= 150 THEN SET rating = 'Cutting Edge';
        WHEN tech_score >= 120 THEN SET rating = 'Advanced';
        WHEN tech_score >= 90 THEN SET rating = 'Standard';
        WHEN tech_score >= 60 THEN SET rating = 'Dated';
        ELSE SET rating = 'Primitive';
    END CASE;
    
    RETURN rating;
END$$

-- ========================================
-- FUNCTION 6: Calculate Optimal Lance Composition
-- ========================================
-- Recommends weight class distribution for a lance (4 mechs)

DROP FUNCTION IF EXISTS `recommend_lance_weight_class`$$

CREATE FUNCTION `recommend_lance_weight_class`(
    p_mission_type_id INT,
    p_position INT  -- 1-4, which mech slot in the lance
)
RETURNS VARCHAR(20)
DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE mission_name VARCHAR(20);
    DECLARE recommendation VARCHAR(20);
    
    -- Get mission type
    SELECT mission_type INTO mission_name
    FROM mission_types
    WHERE mission_type_id = p_mission_type_id;
    
    -- Recommend based on mission and position
    CASE mission_name
        WHEN 'Exterminate' THEN
            -- Heavy hitting lance
            CASE p_position
                WHEN 1 THEN SET recommendation = 'Assault';
                WHEN 2 THEN SET recommendation = 'Heavy';
                WHEN 3 THEN SET recommendation = 'Heavy';
                WHEN 4 THEN SET recommendation = 'Medium';
            END CASE;
        WHEN 'CTF' THEN
            -- Balanced speed and firepower
            CASE p_position
                WHEN 1 THEN SET recommendation = 'Light';
                WHEN 2 THEN SET recommendation = 'Medium';
                WHEN 3 THEN SET recommendation = 'Heavy';
                WHEN 4 THEN SET recommendation = 'Medium';
            END CASE;
        WHEN 'Base Assault' THEN
            -- Maximum firepower
            CASE p_position
                WHEN 1 THEN SET recommendation = 'Assault';
                WHEN 2 THEN SET recommendation = 'Assault';
                WHEN 3 THEN SET recommendation = 'Heavy';
                WHEN 4 THEN SET recommendation = 'Heavy';
            END CASE;
        WHEN 'Tag' THEN
            -- Speed and observation
            CASE p_position
                WHEN 1 THEN SET recommendation = 'Light';
                WHEN 2 THEN SET recommendation = 'Light';
                WHEN 3 THEN SET recommendation = 'Medium';
                WHEN 4 THEN SET recommendation = 'Medium';
            END CASE;
        WHEN 'Strike' THEN
            -- Balanced lance
            CASE p_position
                WHEN 1 THEN SET recommendation = 'Heavy';
                WHEN 2 THEN SET recommendation = 'Medium';
                WHEN 3 THEN SET recommendation = 'Medium';
                WHEN 4 THEN SET recommendation = 'Light';
            END CASE;
        ELSE
            -- Default balanced
            SET recommendation = 'Medium';
    END CASE;
    
    RETURN recommendation;
END$$

-- ========================================
-- FUNCTION 7 (WEIRD): Mech Horoscope
-- ========================================
-- Generates a "fortune" based on mech variant characteristics
-- Was a variation of a "Magic 8 Ball" made my freshman year.

DROP FUNCTION IF EXISTS `get_mech_horoscope`;

CREATE FUNCTION `get_mech_horoscope`(p_variant_id INT)
RETURNS TEXT CHARSET utf8mb4
DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE variant_weight INT;
    DECLARE has_jump_jets TINYINT;
    DECLARE heat_sinks INT;
    DECLARE weapon_count INT;
    DECLARE primary_weapon_type VARCHAR(20);
    DECLARE horoscope TEXT CHARSET utf8mb4;
    DECLARE lucky_number INT;
    
    -- Get mech characteristics
    SELECT 
        v.variant_weight,
        v.jump_jets,
        v.heat_sinks,
        (SELECT COUNT(*) FROM variant_weapons WHERE variant_id = p_variant_id)
    INTO variant_weight, has_jump_jets, heat_sinks, weapon_count
    FROM variants v
    WHERE v.variant_id = p_variant_id;
    
    -- Get primary weapon type (most common)
    SELECT wt.weapon_category INTO primary_weapon_type
    FROM variant_weapons vw
    JOIN weapon_types wt ON vw.weapon_type_id = wt.weapon_type_id
    WHERE vw.variant_id = p_variant_id
    GROUP BY wt.weapon_category
    ORDER BY COUNT(*) DESC
    LIMIT 1;
    
    -- Calculate "lucky number" (just for fun)
    SET lucky_number = (variant_weight + heat_sinks + weapon_count) % 100;
    
    -- Generate horoscope based on characteristics
    SET horoscope = CONCAT(' MECH HOROSCOPE \n\n');
    
    -- Weight-based prediction
    CASE
        WHEN variant_weight <= 35 THEN
            SET horoscope = CONCAT(horoscope, 'Swift Mercury aligns with your lightweight frame. Speed will be your ally this week. ');
        WHEN variant_weight <= 55 THEN
            SET horoscope = CONCAT(horoscope, 'Balanced Venus smiles upon your medium chassis. Versatility brings victory. ');
        WHEN variant_weight <= 75 THEN
            SET horoscope = CONCAT(horoscope, 'Mighty Mars empowers your heavy armor. Stand your ground with confidence. ');
        ELSE
            SET horoscope = CONCAT(horoscope, 'Jupiter''s massive presence mirrors your assault class. Your enemies tremble. ');
    END CASE;
    
    -- Jump jet prediction
    IF has_jump_jets = 1 THEN
        SET horoscope = CONCAT(horoscope, 'The stars align for aerial maneuvers - your jump jets will save you from danger. ');
    ELSE
        SET horoscope = CONCAT(horoscope, 'Keep your feet on the ground - stability is your strength. ');
    END IF;
    
    -- Weapon type prediction
    CASE primary_weapon_type
        WHEN 'Energy' THEN
            SET horoscope = CONCAT(horoscope, 'Energy weapons pulse with cosmic power. Beware overheating when passion runs high. ');
        WHEN 'Ballistic' THEN
            SET horoscope = CONCAT(horoscope, 'Your ballistic weapons echo the certainty of fate. Each shot is destined. ');
        WHEN 'Missile' THEN
            SET horoscope = CONCAT(horoscope, 'Missiles fly like shooting stars - make a wish before firing. ');
        ELSE
            SET horoscope = CONCAT(horoscope, 'Your diverse arsenal reflects the chaos of the universe. Embrace unpredictability. ');
    END CASE;
    
    -- Heat management advice
    IF heat_sinks < 10 THEN
        SET horoscope = CONCAT(horoscope, 'Mercury is in retrograde - your cooling systems need attention! ');
    ELSEIF heat_sinks > 15 THEN
        SET horoscope = CONCAT(horoscope, 'The Ice Giants bless your heat management. Fire at will! ');
    END IF;
    
    -- Lucky number
    SET horoscope = CONCAT(horoscope, '\n\nYour lucky number today is: ', lucky_number, '\n');
    
    -- Random fortune
    CASE (variant_weight + weapon_count) % 5
        WHEN 0 THEN SET horoscope = CONCAT(horoscope, 'Fortune favors the bold - charge into battle!');
        WHEN 1 THEN SET horoscope = CONCAT(horoscope, 'Patience brings rewards - take defensive positions.');
        WHEN 2 THEN SET horoscope = CONCAT(horoscope, 'Teamwork multiplies success - coordinate with your lance.');
        WHEN 3 THEN SET horoscope = CONCAT(horoscope, 'Unexpected opportunities arise - stay alert!');
        ELSE SET horoscope = CONCAT(horoscope, 'The cosmos is uncertain - trust your instincts.');
    END CASE;
    
    RETURN horoscope;
END$$

DELIMITER ;

-- ========================================
-- GRANT EXECUTE PERMISSIONS
-- ========================================

-- Grant to all users
GRANT EXECUTE ON FUNCTION mhrachov_2_db.calculate_variant_dps TO 'app_gm'@'localhost';
GRANT EXECUTE ON FUNCTION mhrachov_2_db.calculate_variant_dps TO 'app_player'@'localhost';
GRANT EXECUTE ON FUNCTION mhrachov_2_db.calculate_variant_dps TO 'app_readonly'@'localhost';
GRANT EXECUTE ON FUNCTION mhrachov_2_db.calculate_variant_dps TO 'app_service'@'%';

GRANT EXECUTE ON FUNCTION mhrachov_2_db.can_pilot_mech TO 'app_gm'@'localhost';
GRANT EXECUTE ON FUNCTION mhrachov_2_db.can_pilot_mech TO 'app_player'@'localhost';
GRANT EXECUTE ON FUNCTION mhrachov_2_db.can_pilot_mech TO 'app_readonly'@'localhost';
GRANT EXECUTE ON FUNCTION mhrachov_2_db.can_pilot_mech TO 'app_service'@'%';

GRANT EXECUTE ON FUNCTION mhrachov_2_db.calculate_battle_efficiency TO 'app_gm'@'localhost';
GRANT EXECUTE ON FUNCTION mhrachov_2_db.calculate_battle_efficiency TO 'app_player'@'localhost';
GRANT EXECUTE ON FUNCTION mhrachov_2_db.calculate_battle_efficiency TO 'app_readonly'@'localhost';
GRANT EXECUTE ON FUNCTION mhrachov_2_db.calculate_battle_efficiency TO 'app_service'@'%';

GRANT EXECUTE ON FUNCTION mhrachov_2_db.estimate_repair_cost TO 'app_gm'@'localhost';
GRANT EXECUTE ON FUNCTION mhrachov_2_db.estimate_repair_cost TO 'app_player'@'localhost';
GRANT EXECUTE ON FUNCTION mhrachov_2_db.estimate_repair_cost TO 'app_readonly'@'localhost';
GRANT EXECUTE ON FUNCTION mhrachov_2_db.estimate_repair_cost TO 'app_service'@'%';

GRANT EXECUTE ON FUNCTION mhrachov_2_db.get_faction_tech_rating TO 'app_gm'@'localhost';
GRANT EXECUTE ON FUNCTION mhrachov_2_db.get_faction_tech_rating TO 'app_player'@'localhost';
GRANT EXECUTE ON FUNCTION mhrachov_2_db.get_faction_tech_rating TO 'app_readonly'@'localhost';
GRANT EXECUTE ON FUNCTION mhrachov_2_db.get_faction_tech_rating TO 'app_service'@'%';

GRANT EXECUTE ON FUNCTION mhrachov_2_db.recommend_lance_weight_class TO 'app_gm'@'localhost';
GRANT EXECUTE ON FUNCTION mhrachov_2_db.recommend_lance_weight_class TO 'app_player'@'localhost';
GRANT EXECUTE ON FUNCTION mhrachov_2_db.recommend_lance_weight_class TO 'app_readonly'@'localhost';
GRANT EXECUTE ON FUNCTION mhrachov_2_db.recommend_lance_weight_class TO 'app_service'@'%';

GRANT EXECUTE ON FUNCTION mhrachov_2_db.get_mech_horoscope TO 'app_gm'@'localhost';
GRANT EXECUTE ON FUNCTION mhrachov_2_db.get_mech_horoscope TO 'app_player'@'localhost';
GRANT EXECUTE ON FUNCTION mhrachov_2_db.get_mech_horoscope TO 'app_readonly'@'localhost';
GRANT EXECUTE ON FUNCTION mhrachov_2_db.get_mech_horoscope TO 'app_service'@'%';

FLUSH PRIVILEGES;

COMMIT;
