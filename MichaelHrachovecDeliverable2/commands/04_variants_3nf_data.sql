-- mhrachov_2_db

-- Insert variants (without JSON weapons field)
INSERT INTO `variants` (`variant_id`, `variant_name`, `faction_id`, `heat_sinks`, `jump_jets`, `walk_speed`, `run_speed`, `variant_weight`, `variant_role`, `mech_name`) VALUES
(1, 'CPLT-C1', 1, 15, 0, 4, 6, 65, 1, 12),
(2, 'AWS-8Q', 1, 24, 0, 3, 5, 80, 3, 2),
(3, 'BJ-1', 4, 11, 1, 4, 6, 45, 3, 1),
(4, 'JVN-10N', 3, 10, 1, 6, 9, 30, 3, 3),
(5, 'FS9-H', 3, 12, 1, 6, 9, 35, 2, 8),
(6, 'RVN-3L', 1, 10, 0, 5, 8, 35, 6, 9),
(7, 'WSP-1A', 12, 10, 1, 6, 9, 20, 6, 7),
(8, 'HBK-4G', 3, 11, 0, 4, 6, 50, 2, 17),
(9, 'CDA-2A', 4, 10, 0, 8, 12, 40, 4, 19),
(10, 'PXH-1', 11, 10, 0, 8, 12, 40, 2, NULL),
(11, 'BJ-3', 3, 14, 1, 4, 6, 45, 3, 1),
(12, 'FS9-M', 3, 10, 1, 6, 9, 35, 2, 8),
(13, 'RVN-1X', 5, 10, 0, 5, 8, 35, 6, 9),
(14, 'JVN-11A', 3, 10, 1, 6, 9, 30, 1, 3),
(15, 'HBK-4P', 3, 18, 0, 4, 6, 50, 2, 17),
(16, 'RFL-3N', 13, 12, 0, 4, 6, 60, 5, 14),
(17, 'CRD-3R', 4, 18, 0, 4, 6, 65, 2, 11),
(18, 'GRF-1N', 3, 12, 1, 5, 8, 55, 2, 15),
(19, 'LCT-1V', 10, 10, 0, 8, 12, 20, 6, 4),
(20, 'SHD-2H', 13, 12, 1, 4, 6, 55, 3, 10),
(21, 'WSP-3S', 3, 10, 1, 6, 9, 20, 6, 7),
(22, 'CDA-3C', 4, 10, 0, 8, 12, 40, 4, 19);

-- Insert variant_weapons (linking variants to their weapons)
-- Variant 1: CPLT-C1
INSERT INTO `variant_weapons` (`variant_weapon_id`, `variant_id`, `weapon_type_id`, `weapon_slot`) VALUES
(1, 1, 1, 1),   -- LRM-15
(2, 1, 1, 2),   -- LRM-15
(3, 1, 2, 3),   -- Medium Laser
(4, 1, 2, 4),   -- Medium Laser
(5, 1, 2, 5),   -- Medium Laser
(6, 1, 2, 6);   -- Medium Laser

-- Variant 2: AWS-8Q
INSERT INTO `variant_weapons` (`variant_weapon_id`, `variant_id`, `weapon_type_id`, `weapon_slot`) VALUES
(7, 2, 3, 1),   -- PPC
(8, 2, 3, 2),   -- PPC
(9, 2, 3, 3);   -- PPC

-- Variant 3: BJ-1
INSERT INTO `variant_weapons` (`variant_weapon_id`, `variant_id`, `weapon_type_id`, `weapon_slot`) VALUES
(10, 3, 4, 1),  -- AC/2
(11, 3, 4, 2),  -- AC/2
(12, 3, 2, 3),  -- Medium Laser
(13, 3, 2, 4),  -- Medium Laser
(14, 3, 2, 5),  -- Medium Laser
(15, 3, 2, 6);  -- Medium Laser

-- Variant 4: JVN-10N
INSERT INTO `variant_weapons` (`variant_weapon_id`, `variant_id`, `weapon_type_id`, `weapon_slot`) VALUES
(16, 4, 5, 1),  -- SRM-6
(17, 4, 5, 2),  -- SRM-6
(18, 4, 2, 3),  -- Medium Laser
(19, 4, 2, 4);  -- Medium Laser

-- Variant 5: FS9-H
INSERT INTO `variant_weapons` (`variant_weapon_id`, `variant_id`, `weapon_type_id`, `weapon_slot`) VALUES
(20, 5, 6, 1),  -- Flamer
(21, 5, 6, 2),  -- Flamer
(22, 5, 2, 3),  -- Medium Laser
(23, 5, 2, 4),  -- Medium Laser
(24, 5, 2, 5),  -- Medium Laser
(25, 5, 2, 6),  -- Medium Laser
(26, 5, 7, 7);  -- Small Laser

-- Variant 6: RVN-3L
INSERT INTO `variant_weapons` (`variant_weapon_id`, `variant_id`, `weapon_type_id`, `weapon_slot`) VALUES
(27, 6, 8, 1),  -- Large Laser
(28, 6, 2, 2),  -- Medium Laser
(29, 6, 2, 3),  -- Medium Laser
(30, 6, 9, 4);  -- TAG

-- Variant 7: WSP-1A
INSERT INTO `variant_weapons` (`variant_weapon_id`, `variant_id`, `weapon_type_id`, `weapon_slot`) VALUES
(31, 7, 2, 1),  -- Medium Laser
(32, 7, 10, 2); -- SRM-2

-- Variant 8: HBK-4G
INSERT INTO `variant_weapons` (`variant_weapon_id`, `variant_id`, `weapon_type_id`, `weapon_slot`) VALUES
(33, 8, 11, 1), -- AC/20
(34, 8, 2, 2),  -- Medium Laser
(35, 8, 2, 3),  -- Medium Laser
(36, 8, 7, 4);  -- Small Laser

-- Variant 9: CDA-2A
INSERT INTO `variant_weapons` (`variant_weapon_id`, `variant_id`, `weapon_type_id`, `weapon_slot`) VALUES
(37, 9, 2, 1),  -- Medium Laser
(38, 9, 2, 2);  -- Medium Laser

-- Variant 10: PXH-1
INSERT INTO `variant_weapons` (`variant_weapon_id`, `variant_id`, `weapon_type_id`, `weapon_slot`) VALUES
(39, 10, 8, 1), -- Large Laser
(40, 10, 2, 2), -- Medium Laser
(41, 10, 2, 3), -- Medium Laser
(42, 10, 7, 4); -- Small Laser

-- Variant 11: BJ-3
INSERT INTO `variant_weapons` (`variant_weapon_id`, `variant_id`, `weapon_type_id`, `weapon_slot`) VALUES
(43, 11, 8, 1), -- Large Laser
(44, 11, 8, 2), -- Large Laser
(45, 11, 2, 3), -- Medium Laser
(46, 11, 2, 4), -- Medium Laser
(47, 11, 2, 5), -- Medium Laser
(48, 11, 2, 6); -- Medium Laser

-- Variant 12: FS9-M
INSERT INTO `variant_weapons` (`variant_weapon_id`, `variant_id`, `weapon_type_id`, `weapon_slot`) VALUES
(49, 12, 6, 1),  -- Flamer
(50, 12, 6, 2),  -- Flamer
(51, 12, 2, 3),  -- Medium Laser
(52, 12, 2, 4),  -- Medium Laser
(53, 12, 15, 5), -- Machine Gun
(54, 12, 15, 6); -- Machine Gun

-- Variant 13: RVN-1X
INSERT INTO `variant_weapons` (`variant_weapon_id`, `variant_id`, `weapon_type_id`, `weapon_slot`) VALUES
(55, 13, 8, 1),  -- Large Laser
(56, 13, 2, 2),  -- Medium Laser
(57, 13, 2, 3),  -- Medium Laser
(58, 13, 12, 4); -- ECM Suite

-- Variant 14: JVN-11A
INSERT INTO `variant_weapons` (`variant_weapon_id`, `variant_id`, `weapon_type_id`, `weapon_slot`) VALUES
(59, 14, 13, 1), -- LRM-5
(60, 14, 13, 2), -- LRM-5
(61, 14, 2, 3),  -- Medium Laser
(62, 14, 2, 4);  -- Medium Laser

-- Variant 15: HBK-4P
INSERT INTO `variant_weapons` (`variant_weapon_id`, `variant_id`, `weapon_type_id`, `weapon_slot`) VALUES
(63, 15, 2, 1),  -- Medium Laser
(64, 15, 2, 2),  -- Medium Laser
(65, 15, 2, 3),  -- Medium Laser
(66, 15, 2, 4),  -- Medium Laser
(67, 15, 2, 5),  -- Medium Laser
(68, 15, 2, 6),  -- Medium Laser
(69, 15, 2, 7),  -- Medium Laser
(70, 15, 2, 8);  -- Medium Laser

-- Variant 16: RFL-3N
INSERT INTO `variant_weapons` (`variant_weapon_id`, `variant_id`, `weapon_type_id`, `weapon_slot`) VALUES
(71, 16, 14, 1), -- AC/5
(72, 16, 14, 2), -- AC/5
(73, 16, 2, 3),  -- Medium Laser
(74, 16, 2, 4),  -- Medium Laser
(75, 16, 2, 5),  -- Medium Laser
(76, 16, 2, 6);  -- Medium Laser

-- Variant 17: CRD-3R
INSERT INTO `variant_weapons` (`variant_weapon_id`, `variant_id`, `weapon_type_id`, `weapon_slot`) VALUES
(77, 17, 1, 1),  -- LRM-15
(78, 17, 1, 2),  -- LRM-15
(79, 17, 2, 3),  -- Medium Laser
(80, 17, 2, 4),  -- Medium Laser
(81, 17, 7, 5),  -- Small Laser
(82, 17, 7, 6),  -- Small Laser
(83, 17, 15, 7), -- Machine Gun
(84, 17, 15, 8); -- Machine Gun

-- Variant 18: GRF-1N
INSERT INTO `variant_weapons` (`variant_weapon_id`, `variant_id`, `weapon_type_id`, `weapon_slot`) VALUES
(85, 18, 16, 1), -- LRM-10
(86, 18, 3, 2);  -- PPC

-- Variant 19: LCT-1V
INSERT INTO `variant_weapons` (`variant_weapon_id`, `variant_id`, `weapon_type_id`, `weapon_slot`) VALUES
(87, 19, 2, 1),  -- Medium Laser
(88, 19, 2, 2);  -- Medium Laser

-- Variant 20: SHD-2H
INSERT INTO `variant_weapons` (`variant_weapon_id`, `variant_id`, `weapon_type_id`, `weapon_slot`) VALUES
(89, 20, 14, 1), -- AC/5
(90, 20, 16, 2), -- LRM-10
(91, 20, 2, 3);  -- Medium Laser

-- Variant 21: WSP-3S
INSERT INTO `variant_weapons` (`variant_weapon_id`, `variant_id`, `weapon_type_id`, `weapon_slot`) VALUES
(92, 21, 2, 1),  -- Medium Laser
(93, 21, 17, 2); -- SRM-4

-- Variant 22: CDA-3C
INSERT INTO `variant_weapons` (`variant_weapon_id`, `variant_id`, `weapon_type_id`, `weapon_slot`) VALUES
(94, 22, 2, 1),  -- Medium Laser
(95, 22, 2, 2),  -- Medium Laser
(96, 22, 5, 3);  -- SRM-6

COMMIT;