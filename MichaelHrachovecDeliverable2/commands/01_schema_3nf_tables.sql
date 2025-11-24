-- mhrachov_2_db

SET SQL_MODE = "NO_AUTO_VALUE_ON_ZERO";
SET AUTOCOMMIT = 0;
START TRANSACTION;
SET time_zone = "+00:00";

-- Table: battles
CREATE TABLE `battles` (
  `battle_id` int(11) NOT NULL,
  `mission_id` varchar(8) NOT NULL,
  `date` int(11) DEFAULT NULL,
  `mission_type` int(11) DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- Table: experience_levels
CREATE TABLE `experience_levels` (
  `experience_levels_id` int(11) NOT NULL,
  `experience_levels_title` varchar(20) DEFAULT NULL,
  `max_weight_class` varchar(20) DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- Table: factions
CREATE TABLE `factions` (
  `faction_id` int(11) NOT NULL,
  `faction_name` varchar(40) NOT NULL,
  `founding_year` int(11) DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- Table: finished_repairs
CREATE TABLE `finished_repairs` (
  `finished_id` int(11) NOT NULL,
  `repair_id` int(11) DEFAULT NULL,
  `completion_time` timestamp NOT NULL DEFAULT current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- Table: mechs
CREATE TABLE `mechs` (
  `mech_id` int(11) NOT NULL,
  `mech_name` varchar(16) NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- Table: mech_battles
CREATE TABLE `mech_battles` (
  `variant_id` int(11) NOT NULL,
  `battle_id` int(11) NOT NULL,
  `pilot_id` int(11) NOT NULL,
  `enemy_destroyed` int(11) DEFAULT NULL,
  `objectives_achieved` int(11) DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- Table: mission_types
CREATE TABLE `mission_types` (
  `mission_type_id` int(11) NOT NULL,
  `mission_type` varchar(20) DEFAULT NULL,
  `min_pilot_numbers` int(11) DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- Table: pilots
CREATE TABLE `pilots` (
  `pilot_id` int(11) NOT NULL,
  `pilot_callsign` varchar(20) NOT NULL,
  `experience_level` int(11) DEFAULT NULL,
  `faction_id` int(11) DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- Table: repairs
CREATE TABLE `repairs` (
  `repair_id` int(11) NOT NULL,
  `variant_id` int(11) DEFAULT NULL,
  `time_to_finish` int(11) DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- Table: roles
CREATE TABLE `roles` (
  `role_id` int(11) NOT NULL,
  `role_name` varchar(10) NOT NULL,
  `primary_range` varchar(10) NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- NEW TABLE: weapon_types
-- Master table for weapon definitions
CREATE TABLE `weapon_types` (
  `weapon_type_id` int(11) NOT NULL,
  `weapon_name` varchar(30) NOT NULL,
  `weapon_category` varchar(20) NOT NULL,
  `base_damage` int(11) NOT NULL,
  `heat_generation` int(11) NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- Table: variants (MODIFIED - removed weapons JSON)
CREATE TABLE `variants` (
  `variant_id` int(11) NOT NULL,
  `variant_name` varchar(16) NOT NULL,
  `faction_id` int(11) DEFAULT NULL,
  `heat_sinks` int(11) DEFAULT NULL,
  `jump_jets` tinyint(1) DEFAULT NULL,
  `walk_speed` int(11) DEFAULT NULL,
  `run_speed` int(11) DEFAULT NULL,
  `variant_weight` int(11) DEFAULT NULL,
  `variant_role` int(11) DEFAULT NULL,
  `mech_name` int(11) DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- NEW TABLE: variant_weapons
-- Junction table linking variants to their weapons
CREATE TABLE `variant_weapons` (
  `variant_weapon_id` int(11) NOT NULL,
  `variant_id` int(11) NOT NULL,
  `weapon_type_id` int(11) NOT NULL,
  `weapon_slot` int(11) DEFAULT NULL COMMENT 'Order of weapon on mech'
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- Table: weights
CREATE TABLE `weights` (
  `weight_id` int(11) NOT NULL,
  `weight_name` varchar(10) NOT NULL,
  `min_weight` int(11) NOT NULL,
  `max_weight` int(11) NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

COMMIT;