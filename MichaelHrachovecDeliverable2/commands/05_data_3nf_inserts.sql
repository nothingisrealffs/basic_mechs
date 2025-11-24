-- mhrachov_2_db

-- Insert data for battles
INSERT INTO `battles` (`battle_id`, `mission_id`, `date`, `mission_type`) VALUES
(1, '1x01', 12043025, 2),
(2, '1x02', 12053025, 3),
(3, '1x03', 12053025, 1),
(4, '1x04', 12053025, 5),
(5, '1x05', 12073025, 4),
(6, '1x06', 12103025, 5);

-- Insert data for experience_levels
INSERT INTO `experience_levels` (`experience_levels_id`, `experience_levels_title`, `max_weight_class`) VALUES
(1, 'Green', 'Light'),
(2, 'Regular', 'Medium'),
(3, 'Veteran', 'Heavy'),
(4, 'Expert', 'Assault');

-- Insert data for factions
INSERT INTO `factions` (`faction_id`, `faction_name`, `founding_year`) VALUES
(1, 'Capellan Confederation', 2367),
(2, 'Draconis Combine', 2319),
(3, 'Federated Suns', 2317),
(4, 'Free Worlds League', 2271),
(5, 'Lyran Commonwealth', 2341),
(6, 'Calderon Protectorate', 3015),
(7, 'Filtvelt Coalition', 3022),
(8, 'Fronc Reaches', 3007),
(9, 'Lothian League', 2912),
(10, 'Magistracy of Canopus', 2530),
(11, 'Marian Hegemony', 2910),
(12, 'Rim Territories', 2913),
(13, 'Taurian Concordat', 2335),
(14, 'Tortuga Dominions', 2998);

-- Insert data for finished_repairs
INSERT INTO `finished_repairs` (`finished_id`, `repair_id`, `completion_time`) VALUES
(1, 2, '2023-12-05 17:02:20');

-- Insert data for mechs
INSERT INTO `mechs` (`mech_id`, `mech_name`) VALUES
(2, 'Awesome'),
(1, 'Blackjack'),
(12, 'Catapult'),
(19, 'Cicada'),
(11, 'Crusader'),
(8, 'Firestarter'),
(15, 'Griffin'),
(17, 'Hunchback'),
(3, 'Javelin'),
(4, 'Locust'),
(13, 'Marauder'),
(18, 'Phoenix Hawk'),
(5, 'Quickdraw'),
(9, 'Raven'),
(14, 'Rifleman'),
(10, 'Shadow Hawk'),
(7, 'Wasp'),
(20, 'Whitworth'),
(6, 'Wolverine');

-- Insert data for mech_battles
INSERT INTO `mech_battles` (`variant_id`, `battle_id`, `pilot_id`, `enemy_destroyed`, `objectives_achieved`) VALUES
(1, 2, 6, 5, 0),
(1, 6, 6, 7, 1),
(2, 1, 4, 3, 0),
(2, 3, 5, 7, 0),
(3, 1, 5, 0, 2),
(3, 4, 6, 4, 2),
(8, 5, 1, 0, 4),
(9, 6, 3, 1, 6),
(10, 6, 3, 4, 3),
(11, 2, 2, 1, 2),
(14, 3, 3, 1, 5),
(15, 2, 5, 2, 6),
(15, 5, 8, 1, 6),
(22, 6, 7, 1, 2);

-- Insert data for mission_types
INSERT INTO `mission_types` (`mission_type_id`, `mission_type`, `min_pilot_numbers`) VALUES
(1, 'CTF', 2),
(2, 'Exterminate', 1),
(3, 'Base Assault', 3),
(4, 'Tag', 4),
(5, 'Strike', 1);

-- Insert data for pilots
INSERT INTO `pilots` (`pilot_id`, `pilot_callsign`, `experience_level`, `faction_id`) VALUES
(1, 'Killmonger', 1, 14),
(2, 'Lynx', 2, 1),
(3, 'Rooster', 1, 3),
(4, 'Atreyu', 4, 5),
(5, 'Bethany', 3, 2),
(6, 'Michael', 3, 3),
(7, 'Potter', 1, 5),
(8, 'Weasles', 1, 10);

-- Insert data for repairs
INSERT INTO `repairs` (`repair_id`, `variant_id`, `time_to_finish`) VALUES
(1, 7, 30),
(2, 3, 0),
(3, 2, 86);

-- Insert data for roles
INSERT INTO `roles` (`role_id`, `role_name`, `primary_range`) VALUES
(1, 'Missiles', 'Long'),
(2, 'Brawler', 'Short'),
(3, 'Assault', 'Medium'),
(4, 'Command', 'Medium'),
(5, 'Sniper', 'Long'),
(6, 'Spotter', 'Short');

-- Insert data for weights
INSERT INTO `weights` (`weight_id`, `weight_name`, `min_weight`, `max_weight`) VALUES
(1, 'Light', 0, 35),
(2, 'Medium', 40, 60),
(3, 'Heavy', 65, 80),
(4, 'Assault', 85, 100);

-- NEW: Insert data for weapon_types
-- Master list of all unique weapons
INSERT INTO `weapon_types` (`weapon_type_id`, `weapon_name`, `weapon_category`, `base_damage`, `heat_generation`) VALUES
(1, 'LRM-15', 'Missile', 9, 5),
(2, 'Medium Laser', 'Energy', 5, 3),
(3, 'PPC', 'Energy', 10, 10),
(4, 'AC/2', 'Ballistic', 2, 1),
(5, 'SRM-6', 'Missile', 8, 4),
(6, 'Flamer', 'Energy', 2, 3),
(7, 'Small Laser', 'Energy', 3, 1),
(8, 'Large Laser', 'Energy', 8, 8),
(9, 'TAG', 'Energy', 0, 0),
(10, 'SRM-2', 'Missile', 4, 2),
(11, 'AC/20', 'Ballistic', 20, 7),
(12, 'ECM Suite', 'Energy', 0, 0),
(13, 'LRM-5', 'Missile', 3, 2),
(14, 'AC/5', 'Ballistic', 5, 1),
(15, 'Machine Gun', 'Ballistic', 2, 0),
(16, 'LRM-10', 'Missile', 6, 4),
(17, 'SRM-4', 'Missile', 6, 3);

COMMIT;