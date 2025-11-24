-- mhrachov_2_db

-- ========================================
-- PRIMARY KEYS AND INDEXES
-- ========================================

-- battles
ALTER TABLE `battles`
  ADD PRIMARY KEY (`battle_id`),
  ADD KEY `mission_type` (`mission_type`);

-- experience_levels
ALTER TABLE `experience_levels`
  ADD PRIMARY KEY (`experience_levels_id`);

-- factions
ALTER TABLE `factions`
  ADD PRIMARY KEY (`faction_id`);

-- finished_repairs
ALTER TABLE `finished_repairs`
  ADD PRIMARY KEY (`finished_id`),
  ADD KEY `repair_id` (`repair_id`);

-- mechs
ALTER TABLE `mechs`
  ADD PRIMARY KEY (`mech_id`),
  ADD UNIQUE KEY `unique_mech_name` (`mech_name`);

-- mech_battles
ALTER TABLE `mech_battles`
  ADD PRIMARY KEY (`variant_id`,`battle_id`,`pilot_id`),
  ADD KEY `battle_id` (`battle_id`),
  ADD KEY `pilot_id` (`pilot_id`);

-- mission_types
ALTER TABLE `mission_types`
  ADD PRIMARY KEY (`mission_type_id`);

-- pilots
ALTER TABLE `pilots`
  ADD PRIMARY KEY (`pilot_id`),
  ADD KEY `faction_id` (`faction_id`),
  ADD KEY `experience_level` (`experience_level`);

-- repairs
ALTER TABLE `repairs`
  ADD PRIMARY KEY (`repair_id`),
  ADD KEY `variant_id` (`variant_id`);

-- roles
ALTER TABLE `roles`
  ADD PRIMARY KEY (`role_id`);

-- weapon_types (NEW)
ALTER TABLE `weapon_types`
  ADD PRIMARY KEY (`weapon_type_id`),
  ADD UNIQUE KEY `unique_weapon_name` (`weapon_name`);

-- variants
ALTER TABLE `variants`
  ADD PRIMARY KEY (`variant_id`),
  ADD UNIQUE KEY `unique_variant_name` (`variant_name`),
  ADD KEY `variant_role` (`variant_role`),
  ADD KEY `mech_name` (`mech_name`),
  ADD KEY `faction_id` (`faction_id`);

-- variant_weapons (NEW)
ALTER TABLE `variant_weapons`
  ADD PRIMARY KEY (`variant_weapon_id`),
  ADD KEY `variant_id` (`variant_id`),
  ADD KEY `weapon_type_id` (`weapon_type_id`);

-- weights
ALTER TABLE `weights`
  ADD PRIMARY KEY (`weight_id`);

-- ========================================
-- AUTO_INCREMENT SETTINGS
-- ========================================

ALTER TABLE `battles`
  MODIFY `battle_id` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=7;

ALTER TABLE `experience_levels`
  MODIFY `experience_levels_id` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=5;

ALTER TABLE `factions`
  MODIFY `faction_id` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=15;

ALTER TABLE `finished_repairs`
  MODIFY `finished_id` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=2;

ALTER TABLE `mechs`
  MODIFY `mech_id` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=22;

ALTER TABLE `mission_types`
  MODIFY `mission_type_id` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=6;

ALTER TABLE `pilots`
  MODIFY `pilot_id` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=9;

ALTER TABLE `repairs`
  MODIFY `repair_id` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=4;

ALTER TABLE `roles`
  MODIFY `role_id` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=7;

ALTER TABLE `weapon_types`
  MODIFY `weapon_type_id` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=18;

ALTER TABLE `variants`
  MODIFY `variant_id` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=23;

ALTER TABLE `variant_weapons`
  MODIFY `variant_weapon_id` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=97;

ALTER TABLE `weights`
  MODIFY `weight_id` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=5;

-- ========================================
-- FOREIGN KEY CONSTRAINTS
-- ========================================

-- battles
ALTER TABLE `battles`
  ADD CONSTRAINT `battles_ibfk_1` FOREIGN KEY (`mission_type`) 
  REFERENCES `mission_types` (`mission_type_id`);

-- finished_repairs
ALTER TABLE `finished_repairs`
  ADD CONSTRAINT `finished_repairs_ibfk_1` FOREIGN KEY (`repair_id`) 
  REFERENCES `repairs` (`repair_id`);

-- mech_battles
ALTER TABLE `mech_battles`
  ADD CONSTRAINT `mech_battles_ibfk_1` FOREIGN KEY (`variant_id`) 
  REFERENCES `variants` (`variant_id`),
  ADD CONSTRAINT `mech_battles_ibfk_2` FOREIGN KEY (`battle_id`) 
  REFERENCES `battles` (`battle_id`),
  ADD CONSTRAINT `mech_battles_ibfk_3` FOREIGN KEY (`pilot_id`) 
  REFERENCES `pilots` (`pilot_id`);

-- pilots
ALTER TABLE `pilots`
  ADD CONSTRAINT `pilots_ibfk_1` FOREIGN KEY (`faction_id`) 
  REFERENCES `factions` (`faction_id`),
  ADD CONSTRAINT `pilots_ibfk_2` FOREIGN KEY (`experience_level`) 
  REFERENCES `experience_levels` (`experience_levels_id`);

-- repairs
ALTER TABLE `repairs`
  ADD CONSTRAINT `repairs_ibfk_1` FOREIGN KEY (`variant_id`) 
  REFERENCES `variants` (`variant_id`);

-- variants
ALTER TABLE `variants`
  ADD CONSTRAINT `variants_ibfk_1` FOREIGN KEY (`variant_role`) 
  REFERENCES `roles` (`role_id`),
  ADD CONSTRAINT `variants_ibfk_2` FOREIGN KEY (`mech_name`) 
  REFERENCES `mechs` (`mech_id`),
  ADD CONSTRAINT `variants_ibfk_3` FOREIGN KEY (`faction_id`) 
  REFERENCES `factions` (`faction_id`);

-- variant_weapons (NEW)
ALTER TABLE `variant_weapons`
  ADD CONSTRAINT `variant_weapons_ibfk_1` FOREIGN KEY (`variant_id`) 
  REFERENCES `variants` (`variant_id`) ON DELETE CASCADE,
  ADD CONSTRAINT `variant_weapons_ibfk_2` FOREIGN KEY (`weapon_type_id`) 
  REFERENCES `weapon_types` (`weapon_type_id`);

COMMIT;