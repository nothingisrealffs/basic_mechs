// MechWarrior Database Web Interface - Docker Version
// Node.js + Express + MySQL - Enhanced with Custom Functions

const express = require('express');
const mysql = require('mysql2/promise');
const bodyParser = require('body-parser');
const cors = require('cors');
const fs = require('fs');

const app = express();

// Load environment variables
const DB_HOST = process.env.DB_HOST || 'localhost';
const DB_PORT = process.env.DB_PORT || 3306;
const DB_USER = process.env.DB_USER || 'app_service';
const DB_PASSWORD = process.env.DB_PASSWORD;
const DB_NAME = process.env.DB_NAME || 'mhrachov_2_db';
const DB_SSL = process.env.DB_SSL === 'true';
const APP_PORT = process.env.APP_PORT || 3000;
const APP_HOST = process.env.APP_HOST || '0.0.0.0';
const NODE_ENV = process.env.NODE_ENV || 'development';

// Validate required environment variables
if (!DB_PASSWORD) {
  console.error('ERROR: DB_PASSWORD environment variable is required');
  process.exit(1);
}

// Middleware
app.use(cors({
  origin: process.env.CORS_ORIGINS ? process.env.CORS_ORIGINS.split(',') : '*'
}));
app.use(bodyParser.json());
app.use(bodyParser.urlencoded({ extended: true }));

// Logging middleware
if (NODE_ENV !== 'production') {
  app.use((req, res, next) => {
    console.log(`[${new Date().toISOString()}] ${req.method} ${req.path}`);
    next();
  });
}

// Database connection pool configuration
const poolConfig = {
  host: DB_HOST,
  port: DB_PORT,
  user: DB_USER,
  password: DB_PASSWORD,
  database: DB_NAME,
  waitForConnections: process.env.DB_WAIT_FOR_CONNECTIONS !== 'false',
  connectionLimit: parseInt(process.env.DB_CONNECTION_LIMIT) || 10,
  queueLimit: parseInt(process.env.DB_QUEUE_LIMIT) || 0
};

// Add SSL configuration if enabled
if (DB_SSL) {
  poolConfig.ssl = {
    rejectUnauthorized: process.env.DB_SSL_REJECT_UNAUTHORIZED !== 'false'
  };
  
  if (process.env.DB_SSL_CA) poolConfig.ssl.ca = process.env.DB_SSL_CA;
  if (process.env.DB_SSL_CERT) poolConfig.ssl.cert = process.env.DB_SSL_CERT;
  if (process.env.DB_SSL_KEY) poolConfig.ssl.key = process.env.DB_SSL_KEY;
}

// Create connection pool
const pool = mysql.createPool(poolConfig);

// Test database connection on startup
(async () => {
  try {
    const connection = await pool.getConnection();
    console.log(`✓ Connected to database at ${DB_HOST}:${DB_PORT}`);
    console.log(`✓ Database: ${DB_NAME}`);
    console.log(`✓ SSL Enabled: ${DB_SSL}`);
    connection.release();
  } catch (error) {
    console.error('✗ Database connection failed:', error.message);
    process.exit(1);
  }
})();

// Global error handler
app.use((err, req, res, next) => {
  console.error(`[ERROR] ${err.stack}`);
  res.status(500).json({ 
    error: NODE_ENV === 'production' ? 'Internal server error' : err.message 
  });
});

// ==========================================
// API ROUTES - BASIC DATA
// ==========================================

app.get('/health', async (req, res) => {
  try {
    const [rows] = await pool.query('SELECT 1');
    res.json({ 
      status: 'healthy', 
      database: 'connected',
      timestamp: new Date().toISOString()
    });
  } catch (error) {
    res.status(503).json({ 
      status: 'unhealthy', 
      database: 'disconnected',
      error: error.message 
    });
  }
});

app.get('/api/mechs', async (req, res) => {
  try {
    const [rows] = await pool.query(`
      SELECT 
        m.mech_id,
        m.mech_name,
        COUNT(v.variant_id) as variant_count
      FROM mechs m
      LEFT JOIN variants v ON m.mech_id = v.mech_name
      GROUP BY m.mech_id, m.mech_name
      ORDER BY m.mech_name
    `);
    res.json(rows);
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

app.get('/api/variants/:id', async (req, res) => {
  try {
    const [rows] = await pool.query(`
      SELECT * FROM view_variant_details WHERE variant_id = ?
    `, [req.params.id]);
    res.json(rows[0]);
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

app.get('/api/variants', async (req, res) => {
  try {
    const [rows] = await pool.query(`
      SELECT * FROM view_variant_details ORDER BY variant_name
    `);
    res.json(rows);
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

app.get('/api/variants/:id/weapons', async (req, res) => {
  try {
    const [rows] = await pool.query(`
      SELECT 
        vw.weapon_slot,
        wt.weapon_name,
        wt.weapon_category,
        wt.base_damage,
        wt.heat_generation
      FROM variant_weapons vw
      JOIN weapon_types wt ON vw.weapon_type_id = wt.weapon_type_id
      WHERE vw.variant_id = ?
      ORDER BY vw.weapon_slot
    `, [req.params.id]);
    res.json(rows);
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

app.get('/api/pilots', async (req, res) => {
  try {
    const [rows] = await pool.query(`
      SELECT 
        p.*,
        f.faction_name,
        el.experience_levels_title,
        el.max_weight_class,
        calculate_pilot_rank(p.pilot_id) as pilot_rank
      FROM pilots p
      JOIN factions f ON p.faction_id = f.faction_id
      JOIN experience_levels el ON p.experience_level = el.experience_levels_id
      ORDER BY p.pilot_callsign
    `);
    res.json(rows);
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

app.get('/api/pilots/:id/battles', async (req, res) => {
  try {
    const [rows] = await pool.query(`
      SELECT 
        b.mission_id,
        b.date,
        mt.mission_type,
        v.variant_name,
        m.mech_name,
        mb.enemy_destroyed,
        mb.objectives_achieved,
        calculate_battle_efficiency(mb.variant_id, mb.battle_id, mb.pilot_id) as efficiency_score
      FROM mech_battles mb
      JOIN battles b ON mb.battle_id = b.battle_id
      JOIN variants v ON mb.variant_id = v.variant_id
      JOIN mechs m ON v.mech_name = m.mech_id
      JOIN mission_types mt ON b.mission_type = mt.mission_type_id
      WHERE mb.pilot_id = ?
      ORDER BY b.date DESC
    `, [req.params.id]);
    res.json(rows);
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

app.get('/api/battles', async (req, res) => {
  try {
    const [rows] = await pool.query(`
      SELECT 
        b.*,
        mt.mission_type,
        mt.min_pilot_numbers,
        COUNT(mb.pilot_id) as pilot_count
      FROM battles b
      JOIN mission_types mt ON b.mission_type = mt.mission_type_id
      LEFT JOIN mech_battles mb ON b.battle_id = mb.battle_id
      GROUP BY b.battle_id
      ORDER BY b.date DESC
    `);
    res.json(rows);
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

app.get('/api/battles/:id', async (req, res) => {
  try {
    const [battle] = await pool.query(`
      SELECT 
        b.*,
        mt.mission_type,
        mt.min_pilot_numbers
      FROM battles b
      JOIN mission_types mt ON b.mission_type = mt.mission_type_id
      WHERE b.battle_id = ?
    `, [req.params.id]);

    const [participants] = await pool.query(`
      SELECT 
        p.pilot_callsign,
        v.variant_name,
        m.mech_name,
        mb.enemy_destroyed,
        mb.objectives_achieved
      FROM mech_battles mb
      JOIN pilots p ON mb.pilot_id = p.pilot_id
      JOIN variants v ON mb.variant_id = v.variant_id
      JOIN mechs m ON v.mech_name = m.mech_id
      WHERE mb.battle_id = ?
    `, [req.params.id]);

    res.json({
      battle: battle[0],
      participants: participants
    });
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

app.get('/api/weapons/stats', async (req, res) => {
  try {
    const [rows] = await pool.query(`SELECT * FROM weapon_usage_stats`);
    res.json(rows);
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

app.get('/api/weapons', async (req, res) => {
  try {
    const [rows] = await pool.query(`SELECT * FROM weapon_types ORDER BY weapon_name`);
    res.json(rows);
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

app.get('/api/repairs', async (req, res) => {
  try {
    const [rows] = await pool.query(`
      SELECT 
        r.repair_id,
        r.time_to_finish,
        v.variant_name,
        m.mech_name,
        v.variant_id
      FROM repairs r
      JOIN variants v ON r.variant_id = v.variant_id
      JOIN mechs m ON v.mech_name = m.mech_id
      WHERE r.time_to_finish > 0
      ORDER BY r.time_to_finish
    `);
    res.json(rows);
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

app.get('/api/mechs/unused', async (req, res) => {
  try {
    const [rows] = await pool.query(`SELECT * FROM unused_mechs`);
    res.json(rows);
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

app.get('/api/factions', async (req, res) => {
  try {
    const [rows] = await pool.query(`
      SELECT 
        f.*,
        COUNT(DISTINCT p.pilot_id) as pilot_count,
        COUNT(DISTINCT v.variant_id) as variant_count,
        get_faction_tech_rating(f.faction_id) as tech_rating
      FROM factions f
      LEFT JOIN pilots p ON f.faction_id = p.faction_id
      LEFT JOIN variants v ON f.faction_id = v.faction_id
      GROUP BY f.faction_id
      ORDER BY f.faction_name
    `);
    res.json(rows);
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

// ==========================================
// API ROUTES - CUSTOM FUNCTIONS
// ==========================================

// Get variant DPS
app.get('/api/variants/:id/dps', async (req, res) => {
  try {
    const [rows] = await pool.query(`
      SELECT calculate_variant_dps(?) as dps
    `, [req.params.id]);
    res.json({ dps: rows[0].dps });
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

// Check pilot compatibility with mech
app.get('/api/compatibility/:pilotId/:variantId', async (req, res) => {
  try {
    const [rows] = await pool.query(`
      SELECT can_pilot_mech(?, ?) as compatibility
    `, [req.params.pilotId, req.params.variantId]);
    res.json({ compatibility: rows[0].compatibility });
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

// Estimate repair cost
app.post('/api/repair-estimate', async (req, res) => {
  try {
    const { variant_id, damage_percent } = req.body;
    const [rows] = await pool.query(`
      SELECT estimate_repair_cost(?, ?) as cost
    `, [variant_id, damage_percent]);
    res.json({ cost: rows[0].cost });
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

// Get lance recommendations
app.get('/api/lance-recommendation/:missionTypeId', async (req, res) => {
  try {
    const [rows] = await pool.query(`
      SELECT 
        recommend_lance_weight_class(?, 1) as position1,
        recommend_lance_weight_class(?, 2) as position2,
        recommend_lance_weight_class(?, 3) as position3,
        recommend_lance_weight_class(?, 4) as position4
    `, [req.params.missionTypeId, req.params.missionTypeId, 
        req.params.missionTypeId, req.params.missionTypeId]);
    res.json(rows[0]);
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

// Get mech horoscope (the fun one!)
app.get('/api/mech-horoscope/:variantId', async (req, res) => {
  try {
    const [rows] = await pool.query(`
      SELECT get_mech_horoscope(?) as horoscope
    `, [req.params.variantId]);
    res.json({ horoscope: rows[0].horoscope });
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

// Get all variants with DPS
app.get('/api/variants-with-stats', async (req, res) => {
  try {
    const [rows] = await pool.query(`
      SELECT 
        v.*,
        m.mech_name,
        f.faction_name,
        r.role_name,
        calculate_variant_dps(v.variant_id) as dps
      FROM variants v
      JOIN mechs m ON v.mech_name = m.mech_id
      JOIN factions f ON v.faction_id = f.faction_id
      LEFT JOIN roles r ON v.variant_role = r.role_id
      ORDER BY dps DESC
    `);
    res.json(rows);
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

// ==========================================
// AUDIT & SECURITY ROUTES
// ==========================================

app.get('/api/audit/recent', async (req, res) => {
  try {
    const [rows] = await pool.query(`SELECT * FROM recent_audit_activity LIMIT 50`);
    res.json(rows);
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

app.get('/api/audit/:table', async (req, res) => {
  try {
    const [rows] = await pool.query(`
      SELECT * FROM audit_log 
      WHERE table_name = ? 
      ORDER BY changed_at DESC 
      LIMIT 100
    `, [req.params.table]);
    res.json(rows);
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

app.get('/api/security/checklist', async (req, res) => {
  try {
    const [rows] = await pool.query(`
      SELECT * FROM security_checklist ORDER BY check_category, check_id
    `);
    res.json(rows);
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

app.put('/api/security/checklist/:id', async (req, res) => {
  try {
    const { is_compliant, notes } = req.body;
    await pool.query(`
      UPDATE security_checklist 
      SET is_compliant = ?, 
          last_verified = NOW(), 
          verified_by = USER(),
          notes = ?
      WHERE check_id = ?
    `, [is_compliant, notes, req.params.id]);
    res.json({ message: 'Security checklist updated' });
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

app.get('/api/pilots/:id/rank', async (req, res) => {
  try {
    const [rows] = await pool.query(`
      SELECT calculate_pilot_rank(?) as pilot_rank
    `, [req.params.id]);
    res.json({ pilot_rank: rows[0].pilot_rank });
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

// ==========================================
// CREATE/UPDATE/DELETE ROUTES
// ==========================================

app.post('/api/pilots', async (req, res) => {
  try {
    const { pilot_callsign, experience_level, faction_id } = req.body;
    const [result] = await pool.query(`
      INSERT INTO pilots (pilot_callsign, experience_level, faction_id)
      VALUES (?, ?, ?)
    `, [pilot_callsign, experience_level, faction_id]);
    res.json({ pilot_id: result.insertId, message: 'Pilot created successfully' });
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

app.post('/api/variants', async (req, res) => {
  const connection = await pool.getConnection();
  try {
    await connection.beginTransaction();

    const { 
      variant_name, faction_id, heat_sinks, jump_jets, 
      walk_speed, run_speed, variant_weight, variant_role, 
      mech_name, weapons 
    } = req.body;

    const [result] = await connection.query(`
      INSERT INTO variants (variant_name, faction_id, heat_sinks, jump_jets, 
                           walk_speed, run_speed, variant_weight, variant_role, mech_name)
      VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
    `, [variant_name, faction_id, heat_sinks, jump_jets, walk_speed, run_speed, 
        variant_weight, variant_role, mech_name]);

    const variantId = result.insertId;

    if (weapons && weapons.length > 0) {
      for (let i = 0; i < weapons.length; i++) {
        await connection.query(`
          INSERT INTO variant_weapons (variant_id, weapon_type_id, weapon_slot)
          VALUES (?, ?, ?)
        `, [variantId, weapons[i].weapon_type_id, i + 1]);
      }
    }

    await connection.commit();
    res.json({ variant_id: variantId, message: 'Variant created successfully' });
  } catch (error) {
    await connection.rollback();
    res.status(500).json({ error: error.message });
  } finally {
    connection.release();
  }
});

app.put('/api/repairs/:id', async (req, res) => {
  try {
    const { time_to_finish } = req.body;
    await pool.query(`
      UPDATE repairs SET time_to_finish = ? WHERE repair_id = ?
    `, [time_to_finish, req.params.id]);
    res.json({ message: 'Repair updated successfully' });
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

app.post('/api/battles', async (req, res) => {
  const connection = await pool.getConnection();
  try {
    await connection.beginTransaction();

    const { mission_id, date, mission_type, participants } = req.body;

    const [result] = await connection.query(`
      INSERT INTO battles (mission_id, date, mission_type)
      VALUES (?, ?, ?)
    `, [mission_id, date, mission_type]);

    const battleId = result.insertId;

    if (participants && participants.length > 0) {
      for (const p of participants) {
        await connection.query(`
          INSERT INTO mech_battles (variant_id, battle_id, pilot_id, 
                                   enemy_destroyed, objectives_achieved)
          VALUES (?, ?, ?, ?, ?)
        `, [p.variant_id, battleId, p.pilot_id, p.enemy_destroyed || 0, 
            p.objectives_achieved || 0]);
      }
    }

    await connection.commit();
    res.json({ battle_id: battleId, message: 'Battle created successfully' });
  } catch (error) {
    await connection.rollback();
    res.status(500).json({ error: error.message });
  } finally {
    connection.release();
  }
});

// ==========================================
// HTML FRONTEND
// ==========================================

app.get('/', (req, res) => {
  res.send(`
<!DOCTYPE HTML>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>MechWarrior Database - Command Center</title>
    <style>
        :root {
            --primary: #2a5298;
            --primary-dark: #1e3c72;
            --accent: #667eea;
            --success: #10b981;
            --warning: #f59e0b;
            --danger: #ef4444;
            --bg-dark: #1a202c;
            --bg-card: #2d3748;
            --text-light: #f7fafc;
            --text-muted: #a0aec0;
            --border: #4a5568;
        }
        
        * { margin: 0; padding: 0; box-sizing: border-box; }
        
        body {
            font-family: 'Segoe UI', system-ui, -apple-system, sans-serif;
            background: linear-gradient(135deg, var(--primary-dark) 0%, var(--primary) 50%, #2d4a7c 100%);
            color: var(--text-light);
            min-height: 100vh;
            line-height: 1.6;
        }
        
        .container {
            max-width: 1600px;
            margin: 0 auto;
            padding: 20px;
        }
        
        header {
            text-align: center;
            padding: 40px 20px;
            margin-bottom: 30px;
            background: rgba(0,0,0,0.3);
            border-radius: 15px;
            box-shadow: 0 10px 40px rgba(0,0,0,0.3);
        }
        
        h1 {
            font-size: 3.5em;
            text-shadow: 3px 3px 6px rgba(0,0,0,0.7);
            margin-bottom: 10px;
            background: linear-gradient(to right, #fff, #e0e7ff);
            -webkit-background-clip: text;
            -webkit-text-fill-color: transparent;
            background-clip: text;
        }
        
        .subtitle {
            font-size: 1.3em;
            opacity: 0.95;
            color: var(--text-muted);
        }
        
        .tabs-container {
            background: rgba(0,0,0,0.2);
            padding: 15px;
            border-radius: 12px;
            margin-bottom: 25px;
            box-shadow: inset 0 2px 10px rgba(0,0,0,0.2);
        }
        
        .tabs {
            display: grid;
            grid-template-columns: repeat(auto-fit, minmax(140px, 1fr));
            gap: 12px;
        }
        
        .tab {
            padding: 14px 20px;
            background: rgba(255,255,255,0.08);
            border: 2px solid rgba(255,255,255,0.15);
            border-radius: 10px;
            cursor: pointer;
            transition: all 0.3s ease;
            font-size: 0.95em;
            font-weight: 600;
            color: var(--text-light);
            text-align: center;
            position: relative;
            overflow: hidden;
        }
        
        .tab::before {
            content: '';
            position: absolute;
            top: 0;
            left: -100%;
            width: 100%;
            height: 100%;
            background: linear-gradient(90deg, transparent, rgba(255,255,255,0.1), transparent);
            transition: left 0.5s;
        }
        
        .tab:hover::before {
            left: 100%;
        }
        
        .tab:hover {
            background: rgba(255,255,255,0.15);
            transform: translateY(-3px);
            box-shadow: 0 5px 20px rgba(0,0,0,0.3);
        }
        
        .tab.active {
            background: linear-gradient(135deg, var(--accent), var(--primary));
            border-color: rgba(255,255,255,0.4);
            box-shadow: 0 5px 25px rgba(102, 126, 234, 0.4);
            transform: scale(1.05);
        }
        
        .content {
            background: rgba(255,255,255,0.97);
            padding: 35px;
            border-radius: 15px;
            color: #1a202c;
            box-shadow: 0 15px 50px rgba(0,0,0,0.4);
            min-height: 600px;
            backdrop-filter: blur(10px);
        }
        
        .tab-content { 
            display: none; 
            animation: fadeIn 0.5s ease-in;
        }
        
        .tab-content.active { 
            display: block; 
        }
        
        @keyframes fadeIn {
            from { opacity: 0; transform: translateY(20px); }
            to { opacity: 1; transform: translateY(0); }
        }
        
        table {
            width: 100%;
            border-collapse: collapse;
            margin-top: 25px;
            background: #fff;
            box-shadow: 0 4px 15px rgba(0,0,0,0.1);
            border-radius: 10px;
            overflow: hidden;
        }
        
        th, td {
            padding: 14px 18px;
            text-align: left;
            border-bottom: 1px solid #e2e8f0;
        }
        
        th {
            background: linear-gradient(135deg, var(--primary), var(--accent));
            color: white;
            font-weight: 700;
            text-transform: uppercase;
            font-size: 0.85em;
            letter-spacing: 0.5px;
            position: sticky;
            top: 0;
            z-index: 10;
        }
        
        tr:hover {
            background: #f7fafc;
            transform: scale(1.01);
            box-shadow: 0 2px 8px rgba(0,0,0,0.05);
        }
        
        tr:last-child td {
            border-bottom: none;
        }
        
        .card {
            background: linear-gradient(135deg, #ffffff 0%, #f8fafc 100%);
            padding: 25px;
            margin: 20px 0;
            border-radius: 12px;
            border-left: 5px solid var(--primary);
            box-shadow: 0 4px 15px rgba(0,0,0,0.08);
            transition: all 0.3s ease;
        }
        
        .card:hover {
            transform: translateY(-3px);
            box-shadow: 0 8px 25px rgba(0,0,0,0.15);
        }
        
        .card h3 {
            color: var(--primary);
            margin-bottom: 15px;
            font-size: 1.5em;
            display: flex;
            align-items: center;
            gap: 10px;
        }
        
        .stats {
            display: grid;
            grid-template-columns: repeat(auto-fit, minmax(220px, 1fr));
            gap: 20px;
            margin: 25px 0;
        }
        
        .stat-box {
            background: linear-gradient(135deg, var(--accent) 0%, #764ba2 100%);
            padding: 25px;
            border-radius: 12px;
            color: white;
            text-align: center;
            box-shadow: 0 6px 20px rgba(102, 126, 234, 0.3);
            transition: all 0.3s ease;
        }
        
        .stat-box:hover {
            transform: translateY(-5px) scale(1.05);
            box-shadow: 0 10px 30px rgba(102, 126, 234, 0.5);
        }
        
        .stat-value {
            font-size: 3em;
            font-weight: 800;
            margin: 15px 0;
            text-shadow: 2px 2px 4px rgba(0,0,0,0.2);
        }
        
        .stat-label {
            font-size: 0.95em;
            opacity: 0.95;
            text-transform: uppercase;
            letter-spacing: 1px;
            font-weight: 600;
        }
        
        .loading {
            text-align: center;
            padding: 60px;
            font-size: 1.3em;
            color: #64748b;
        }
        
        .loading::after {
            content: '...';
            animation: dots 1.5s steps(4, end) infinite;
        }
        
        @keyframes dots {
            0%, 20% { content: '.'; }
            40% { content: '..'; }
            60%, 100% { content: '...'; }
        }
        
        .badge {
            display: inline-block;
            padding: 6px 14px;
            border-radius: 20px;
            font-size: 0.85em;
            font-weight: 600;
            text-transform: uppercase;
            letter-spacing: 0.5px;
        }
        
        .badge-energy { background: #fef3c7; color: #92400e; border: 2px solid #fbbf24; }
        .badge-ballistic { background: #ede9fe; color: #5b21b6; border: 2px solid #8b5cf6; }
        .badge-missile { background: #fee2e2; color: #991b1b; border: 2px solid #f87171; }
        .badge-success { background: #d1fae5; color: #065f46; border: 2px solid #10b981; }
        .badge-warning { background: #fed7aa; color: #92400e; border: 2px solid #f59e0b; }
        .badge-info { background: #dbeafe; color: #1e40af; border: 2px solid #3b82f6; }
        
        .error {
            background: linear-gradient(135deg, #fee2e2 0%, #fecaca 100%);
            color: #991b1b;
            padding: 20px;
            border-radius: 10px;
            margin: 15px 0;
            border-left: 5px solid #dc2626;
            box-shadow: 0 4px 12px rgba(220, 38, 38, 0.2);
        }
        
        button, .btn {
            padding: 12px 24px;
            background: linear-gradient(135deg, var(--primary), var(--accent));
            color: white;
            border: none;
            border-radius: 8px;
            cursor: pointer;
            font-size: 1em;
            font-weight: 600;
            transition: all 0.3s ease;
            box-shadow: 0 4px 12px rgba(42, 82, 152, 0.3);
        }
        
        button:hover, .btn:hover {
            transform: translateY(-2px);
            box-shadow: 0 6px 20px rgba(42, 82, 152, 0.5);
            background: linear-gradient(135deg, var(--accent), var(--primary));
        }
        
        button:active, .btn:active {
            transform: translateY(0);
        }
        
        .tool-section {
            background: linear-gradient(135deg, #f0f9ff 0%, #e0f2fe 100%);
            padding: 25px;
            margin: 20px 0;
            border-radius: 12px;
            border: 2px solid #0ea5e9;
            box-shadow: 0 4px 15px rgba(14, 165, 233, 0.2);
        }
        
        .tool-section h3 {
            color: #0c4a6e;
            margin-bottom: 15px;
            font-size: 1.3em;
        }
        
        .input-group {
            margin: 15px 0;
        }
        
        .input-group label {
            display: block;
            margin-bottom: 8px;
            font-weight: 600;
            color: #1e40af;
        }
        
        .input-group select,
        .input-group input {
            width: 100%;
            padding: 12px;
            border: 2px solid #cbd5e1;
            border-radius: 8px;
            font-size: 1em;
            transition: all 0.3s;
        }
        
        .input-group select:focus,
        .input-group input:focus {
            outline: none;
            border-color: var(--accent);
            box-shadow: 0 0 0 3px rgba(102, 126, 234, 0.2);
        }
        
        .result-box {
            background: white;
            padding: 20px;
            margin-top: 20px;
            border-radius: 10px;
            border: 2px solid #e5e7eb;
            box-shadow: 0 2px 10px rgba(0,0,0,0.05);
        }
        
        .result-box h4 {
            color: var(--primary);
            margin-bottom: 10px;
        }
        
        .horoscope-box {
            background: linear-gradient(135deg, #fef3c7 0%, #fde68a 100%);
            padding: 25px;
            border-radius: 15px;
            border: 3px solid #f59e0b;
            box-shadow: 0 8px 25px rgba(245, 158, 11, 0.3);
            margin: 20px 0;
            white-space: pre-wrap;
            font-family: 'Georgia', serif;
            line-height: 1.8;
            color: #78350f;
        }
        
        .metric {
            display: inline-block;
            margin: 5px 10px 5px 0;
            padding: 8px 16px;
            background: #f1f5f9;
            border-radius: 8px;
            font-weight: 600;
            color: #334155;
            border: 2px solid #cbd5e1;
        }
        
        .metric-label {
            color: #64748b;
            font-size: 0.85em;
            margin-right: 5px;
        }
        
        .dps-bar {
            height: 25px;
            background: linear-gradient(90deg, var(--success) 0%, var(--warning) 50%, var(--danger) 100%);
            border-radius: 12px;
            position: relative;
            overflow: hidden;
            box-shadow: inset 0 2px 5px rgba(0,0,0,0.2);
        }
        
        .dps-bar::after {
            content: '';
            position: absolute;
            top: 0;
            left: 0;
            right: 0;
            bottom: 0;
            background: linear-gradient(90deg, transparent, rgba(255,255,255,0.3), transparent);
            animation: shimmer 2s infinite;
        }
        
        @keyframes shimmer {
            0% { transform: translateX(-100%); }
            100% { transform: translateX(100%); }
        }
        
        .compatibility-check {
            display: flex;
            gap: 15px;
            align-items: center;
            margin: 15px 0;
        }
        
        .compatibility-result {
            flex: 1;
            padding: 15px;
            border-radius: 8px;
            font-weight: 600;
            text-align: center;
        }
        
        .compatible {
            background: #d1fae5;
            color: #065f46;
            border: 2px solid #10b981;
        }
        
        .incompatible {
            background: #fee2e2;
            color: #991b1b;
            border: 2px solid #ef4444;
        }
        
        .lance-grid {
            display: grid;
            grid-template-columns: repeat(4, 1fr);
            gap: 15px;
            margin: 20px 0;
        }
        
        .lance-slot {
            background: white;
            padding: 20px;
            border-radius: 10px;
            text-align: center;
            border: 3px solid #cbd5e1;
            box-shadow: 0 2px 10px rgba(0,0,0,0.05);
            transition: all 0.3s;
        }
        
        .lance-slot:hover {
            transform: translateY(-5px);
            box-shadow: 0 5px 20px rgba(0,0,0,0.15);
        }
        
        .lance-slot h4 {
            color: var(--primary);
            margin-bottom: 10px;
        }
        
        .weight-class {
            font-size: 1.5em;
            font-weight: 700;
            color: #334155;
            margin: 10px 0;
        }
        
        .search-box {
            width: 100%;
            padding: 15px 20px;
            font-size: 1.1em;
            border: 3px solid #cbd5e1;
            border-radius: 10px;
            margin-bottom: 20px;
            transition: all 0.3s;
        }
        
        .search-box:focus {
            outline: none;
            border-color: var(--accent);
            box-shadow: 0 0 0 4px rgba(102, 126, 234, 0.2);
        }
        
        @media (max-width: 768px) {
            h1 { font-size: 2.5em; }
            .tabs { grid-template-columns: repeat(2, 1fr); }
            .stats { grid-template-columns: 1fr; }
            .lance-grid { grid-template-columns: repeat(2, 1fr); }
        }
    </style>
</head>
<body>
    <div class="container">
        <header>
            <h1>MechWarrior Command Center</h1>
            <p class="subtitle">BattleMech Management & Analytics System</p>
        </header>

        <div class="tabs-container">
            <div class="tabs">
                <button class="tab active" onclick="showTab('overview')">Overview</button>
                <button class="tab" onclick="showTab('mechs')">Mechs</button>
                <button class="tab" onclick="showTab('pilots')">Pilots</button>
                <button class="tab" onclick="showTab('battles')">Battles</button>
                <button class="tab" onclick="showTab('weapons')">Weapons</button>
                <button class="tab" onclick="showTab('tools')">Tools</button>
                <button class="tab" onclick="showTab('repairs')">Repairs</button>
                <button class="tab" onclick="showTab('audit')">Audit</button>
            </div>
        </div>

        <div class="content">
            <div id="overview" class="tab-content active">
                <h2>Command Center Overview</h2>
                <div class="stats" id="stats"></div>
                <div class="card">
                    <h3>Top Performing Pilots</h3>
                    <div id="top-pilots"></div>
                </div>
                <div class="card">
                    <h3>Unused Mechs</h3>
                    <div id="unused-mechs"></div>
                </div>
            </div>

            <div id="mechs" class="tab-content">
                <h2>Mech Variants Database</h2>
                <input type="text" class="search-box" id="mech-search" placeholder="Search mechs by name, variant, or faction...">
                <div id="mechs-list"></div>
            </div>

            <div id="pilots" class="tab-content">
                <h2>Pilot Roster</h2>
                <input type="text" class="search-box" id="pilot-search" placeholder="Search pilots by callsign, faction, or rank...">
                <div id="pilots-list"></div>
            </div>

            <div id="battles" class="tab-content">
                <h2>Mission History</h2>
                <div id="battles-list"></div>
            </div>

            <div id="weapons" class="tab-content">
                <h2>Weapon Arsenal Statistics</h2>
                <div id="weapons-list"></div>
            </div>

            <div id="tools" class="tab-content">
                <h2>Tactical Tools & Calculators</h2>
                
                <div class="tool-section">
                    <h3>DPS Calculator</h3>
                    <div class="input-group">
                        <label>Select Mech Variant:</label>
                        <select id="dps-variant-select"></select>
                    </div>
                    <button onclick="calculateDPS()">Calculate DPS</button>
                    <div id="dps-result"></div>
                </div>

                <div class="tool-section">
                    <h3>Pilot Compatibility Checker</h3>
                    <div style="display: grid; grid-template-columns: 1fr 1fr; gap: 15px;">
                        <div class="input-group">
                            <label>Select Pilot:</label>
                            <select id="compat-pilot-select"></select>
                        </div>
                        <div class="input-group">
                            <label>Select Mech:</label>
                            <select id="compat-mech-select"></select>
                        </div>
                    </div>
                    <button onclick="checkCompatibility()">Check Compatibility</button>
                    <div id="compat-result"></div>
                </div>

                <div class="tool-section">
                    <h3>Repair Cost Estimator</h3>
                    <div style="display: grid; grid-template-columns: 1fr 1fr; gap: 15px;">
                        <div class="input-group">
                            <label>Select Mech Variant:</label>
                            <select id="repair-variant-select"></select>
                        </div>
                        <div class="input-group">
                            <label>Damage Percentage (0-100):</label>
                            <input type="number" id="damage-percent" min="0" max="100" value="50">
                        </div>
                    </div>
                    <button onclick="estimateRepair()">Estimate Cost</button>
                    <div id="repair-result"></div>
                </div>

                <div class="tool-section">
                    <h3>Lance Composition Advisor</h3>
                    <div class="input-group">
                        <label>Select Mission Type:</label>
                        <select id="lance-mission-select"></select>
                    </div>
                    <button onclick="getLanceRecommendation()">Get Recommendation</button>
                    <div id="lance-result"></div>
                </div>

                <div class="tool-section" style="background: linear-gradient(135deg, #fef3c7 0%, #fde68a 100%); border-color: #f59e0b;">
                    <h3>Mech Horoscope (For Fun!)</h3>
                    <div class="input-group">
                        <label>Select Your Mech:</label>
                        <select id="horoscope-variant-select"></select>
                    </div>
                    <button onclick="getMechHoroscope()">Get Horoscope</button>
                    <div id="horoscope-result"></div>
                </div>
            </div>

            <div id="repairs" class="tab-content">
                <h2>Repair Bay Status</h2>
                <div id="repairs-list"></div>
            </div>

            <div id="audit" class="tab-content">
                <h2>System Audit Log</h2>
                <p style="color: #64748b; margin-bottom: 20px;">Track all database changes and modifications</p>
                <div id="audit-list"></div>
            </div>
        </div>
    </div>

    <script>
        const API_BASE = window.location.origin + '/api';
        let allVariants = [];
        let allPilots = [];
        let allMissionTypes = [];

        function showTab(tabName) {
            document.querySelectorAll('.tab').forEach(t => t.classList.remove('active'));
            document.querySelectorAll('.tab-content').forEach(c => c.classList.remove('active'));
            event.target.classList.add('active');
            document.getElementById(tabName).classList.add('active');
            
            switch(tabName) {
                case 'overview': loadOverview(); break;
                case 'mechs': loadMechs(); break;
                case 'pilots': loadPilots(); break;
                case 'battles': loadBattles(); break;
                case 'weapons': loadWeapons(); break;
                case 'tools': loadTools(); break;
                case 'repairs': loadRepairs(); break;
                case 'audit': loadAuditLog(); break;
            }
        }

        async function loadOverview() {
            const stats = document.getElementById('stats');
            const topPilots = document.getElementById('top-pilots');
            const unused = document.getElementById('unused-mechs');
            
            stats.innerHTML = '<div class="loading">Loading command center data</div>';
            
            try {
                const [mechs, pilots, battles, weapons, factions] = await Promise.all([
                    fetch(API_BASE + '/mechs').then(r => r.json()),
                    fetch(API_BASE + '/pilots').then(r => r.json()),
                    fetch(API_BASE + '/battles').then(r => r.json()),
                    fetch(API_BASE + '/weapons').then(r => r.json()),
                    fetch(API_BASE + '/factions').then(r => r.json())
                ]);

                let variantCount = 0;
                mechs.forEach(m => variantCount += m.variant_count);

                stats.innerHTML = \`
                    <div class="stat-box">
                        <div class="stat-label">Mech Types</div>
                        <div class="stat-value">\${mechs.length}</div>
                    </div>
                    <div class="stat-box">
                        <div class="stat-label">Variants</div>
                        <div class="stat-value">\${variantCount}</div>
                    </div>
                    <div class="stat-box">
                        <div class="stat-label">Active Pilots</div>
                        <div class="stat-value">\${pilots.length}</div>
                    </div>
                    <div class="stat-box">
                        <div class="stat-label">Missions Complete</div>
                        <div class="stat-value">\${battles.length}</div>
                    </div>
                    <div class="stat-box">
                        <div class="stat-label">Weapon Types</div>
                        <div class="stat-value">\${weapons.length}</div>
                    </div>
                    <div class="stat-box">
                        <div class="stat-label">Factions</div>
                        <div class="stat-value">\${factions.length}</div>
                    </div>
                \`;

                // Top pilots sorted by rank
                const rankOrder = { 'Elite': 1, 'Veteran': 2, 'Regular': 3, 'Rookie': 4 };
                const sortedPilots = pilots.sort((a, b) => rankOrder[a.pilot_rank] - rankOrder[b.pilot_rank]);
                
                topPilots.innerHTML = '<table><thead><tr><th>Callsign</th><th>Rank</th><th>Experience</th><th>Faction</th></tr></thead><tbody>' +
                    sortedPilots.slice(0, 5).map(p => \`
                        <tr>
                            <td><strong>\${p.pilot_callsign}</strong></td>
                            <td><span class="badge badge-success">\${p.pilot_rank}</span></td>
                            <td>\${p.experience_levels_title}</td>
                            <td>\${p.faction_name}</td>
                        </tr>
                    \`).join('') +
                    '</tbody></table>';

                const unusedData = await fetch(API_BASE + '/mechs/unused').then(r => r.json());
                if (unusedData.length === 0) {
                    unused.innerHTML = '<p style="color: #10b981; font-weight: 600;">All mechs have seen combat!</p>';
                } else {
                    unused.innerHTML = '<table><thead><tr><th>Mech</th><th>Variant</th><th>Tonnage</th><th>Total Damage</th></tr></thead><tbody>' +
                        unusedData.map(m => \`<tr><td>\${m['Mech Name']}</td><td>\${m['Variant Name']}</td><td>\${m.Tonnage}t</td><td>\${m['Total Damage']}</td></tr>\`).join('') +
                        '</tbody></table>';
                }
            } catch (error) {
                stats.innerHTML = '<div class="error">⚠️ Error loading data: ' + error.message + '</div>';
            }
        }

        async function loadMechs() {
            const container = document.getElementById('mechs-list');
            container.innerHTML = '<div class="loading">Loading mech database</div>';
            
            try {
                const response = await fetch(API_BASE + '/variants-with-stats');
                const variants = await response.json();
                
                // Check if response is an error object
                if (variants.error) {
                    throw new Error(variants.error);
                }
                
                // Ensure variants is an array
                if (!Array.isArray(variants)) {
                    throw new Error('Invalid data format received');
                }
                
                allVariants = variants;
                
                displayMechs(variants);
                
                // Setup search
                document.getElementById('mech-search').oninput = (e) => {
                    const search = e.target.value.toLowerCase();
                    const filtered = allVariants.filter(v => 
                        v.variant_name.toLowerCase().includes(search) ||
                        v.mech_name.toLowerCase().includes(search) ||
                        v.faction_name.toLowerCase().includes(search)
                    );
                    displayMechs(filtered);
                };
            } catch (error) {
                container.innerHTML = '<div class="error">Error loading mechs: ' + error.message + '</div>';
            }
        }

        function displayMechs(variants) {
            const container = document.getElementById('mechs-list');
            container.innerHTML = '<table><thead><tr><th>Variant</th><th>Mech</th><th>Faction</th><th>Weight</th><th>Role</th><th>DPS</th><th>Heat</th><th>Jump Jets</th></tr></thead><tbody>' +
                variants.map(v => {
                    const dpsValue = v.dps ? parseFloat(v.dps).toFixed(1) : '0.0';
                    return '<tr onclick="showMechDetails(' + v.variant_id + ')" style="cursor: pointer;">' +
                        '<td><strong>' + v.variant_name + '</strong></td>' +
                        '<td>' + v.mech_name + '</td>' +
                        '<td>' + v.faction_name + '</td>' +
                        '<td><span class="metric">' + v.variant_weight + 't</span></td>' +
                        '<td>' + (v.role_name || 'N/A') + '</td>' +
                        '<td><span class="badge badge-info">' + dpsValue + '</span></td>' +
                        '<td><span class="metric">' + v.heat_sinks + '</span></td>' +
                        '<td>' + (v.jump_jets ? 'Yes' : 'No') + '</td>' +
                        '</tr>';
                }).join('') +
                '</tbody></table>';
        }

        async function showMechDetails(variantId) {
            try {
                const [variant, weapons, dps, horoscope] = await Promise.all([
                    fetch(API_BASE + '/variants/' + variantId).then(r => r.json()),
                    fetch(API_BASE + '/variants/' + variantId + '/weapons').then(r => r.json()),
                    fetch(API_BASE + '/variants/' + variantId + '/dps').then(r => r.json()),
                    fetch(API_BASE + '/mech-horoscope/' + variantId).then(r => r.json())
                ]);
                
                alert(\`Mech Details: \${variant.variant_name}\\n\\nDPS: \${dps.dps}\\nWeapons: \${weapons.length}\\n\\nClick Tools tab for full horoscope!\`);
            } catch (error) {
                alert('Error loading details: ' + error.message);
            }
        }

        async function loadPilots() {
            const container = document.getElementById('pilots-list');
            container.innerHTML = '<div class="loading">Loading pilot roster</div>';
            
            try {
                const pilots = await fetch(API_BASE + '/pilots').then(r => r.json());
                allPilots = pilots;
                
                displayPilots(pilots);
                
                // Setup search
                document.getElementById('pilot-search').oninput = (e) => {
                    const search = e.target.value.toLowerCase();
                    const filtered = allPilots.filter(p => 
                        p.pilot_callsign.toLowerCase().includes(search) ||
                        p.faction_name.toLowerCase().includes(search) ||
                        p.pilot_rank.toLowerCase().includes(search)
                    );
                    displayPilots(filtered);
                };
            } catch (error) {
                container.innerHTML = '<div class="error">⚠️ Error loading pilots: ' + error.message + '</div>';
            }
        }

        function displayPilots(pilots) {
            const container = document.getElementById('pilots-list');
            container.innerHTML = '<table><thead><tr><th>Callsign</th><th>Rank</th><th>Experience</th><th>Max Weight</th><th>Faction</th></tr></thead><tbody>' +
                pilots.map(p => \`
                    <tr>
                        <td><strong>\${p.pilot_callsign}</strong></td>
                        <td><span class="badge badge-success">\${p.pilot_rank}</span></td>
                        <td>\${p.experience_levels_title}</td>
                        <td><span class="badge badge-info">\${p.max_weight_class}</span></td>
                        <td>\${p.faction_name}</td>
                    </tr>
                \`).join('') +
                '</tbody></table>';
        }

        async function loadBattles() {
            const container = document.getElementById('battles-list');
            container.innerHTML = '<div class="loading">Loading mission history</div>';
            
            try {
                const battles = await fetch(API_BASE + '/battles').then(r => r.json());
                
                container.innerHTML = '<table><thead><tr><th>Mission ID</th><th>Date</th><th>Type</th><th>Pilots</th><th>Min Required</th></tr></thead><tbody>' +
                    battles.map(b => \`
                        <tr>
                            <td><strong>\${b.mission_id}</strong></td>
                            <td>\${b.date}</td>
                            <td><span class="badge badge-warning">\${b.mission_type}</span></td>
                            <td>\${b.pilot_count}</td>
                            <td>\${b.min_pilot_numbers}</td>
                        </tr>
                    \`).join('') +
                    '</tbody></table>';
            } catch (error) {
                container.innerHTML = '<div class="error">⚠️ Error loading battles: ' + error.message + '</div>';
            }
        }

        async function loadWeapons() {
            const container = document.getElementById('weapons-list');
            container.innerHTML = '<div class="loading">Loading weapon statistics</div>';
            
            try {
                const weapons = await fetch(API_BASE + '/weapons/stats').then(r => r.json());
                
                container.innerHTML = '<table><thead><tr><th>Weapon</th><th>Category</th><th>Damage</th><th>Heat</th><th>Times Used</th><th>Variants</th></tr></thead><tbody>' +
                    weapons.map(w => {
                        let categoryClass = 'badge-info';
                        if (w.weapon_category === 'Energy') categoryClass = 'badge-energy';
                        if (w.weapon_category === 'Ballistic') categoryClass = 'badge-ballistic';
                        if (w.weapon_category === 'Missile') categoryClass = 'badge-missile';
                        
                        return \`
                        <tr>
                            <td><strong>\${w.weapon_name}</strong></td>
                            <td><span class="badge \${categoryClass}">\${w.weapon_category}</span></td>
                            <td><span class="metric">\${w.base_damage}</span></td>
                            <td><span class="metric">\${w.heat_generation}</span></td>
                            <td>\${w.times_used}</td>
                            <td>\${w.variants_using}</td>
                        </tr>
                    \`}).join('') +
                    '</tbody></table>';
            } catch (error) {
                container.innerHTML = '<div class="error">⚠️ Error loading weapons: ' + error.message + '</div>';
            }
        }

        async function loadTools() {
            try {
                // Load variants for dropdowns
                if (allVariants.length === 0) {
                    allVariants = await fetch(API_BASE + '/variants').then(r => r.json());
                }
                if (allPilots.length === 0) {
                    allPilots = await fetch(API_BASE + '/pilots').then(r => r.json());
                }
                if (allMissionTypes.length === 0) {
                    allMissionTypes = await fetch(API_BASE + '/battles').then(r => r.json())
                        .then(battles => {
                            const types = {};
                            battles.forEach(b => {
                                if (!types[b.mission_type]) {
                                    types[b.mission_type] = { id: b.mission_type, name: b.mission_type };
                                }
                            });
                            return Object.values(types);
                        });
                }
                
                // Populate dropdowns
                const variantOptions = allVariants.map(v => \`<option value="\${v.variant_id}">\${v.variant_name} - \${v.mech_name}</option>\`).join('');
                document.getElementById('dps-variant-select').innerHTML = variantOptions;
                document.getElementById('compat-mech-select').innerHTML = variantOptions;
                document.getElementById('repair-variant-select').innerHTML = variantOptions;
                document.getElementById('horoscope-variant-select').innerHTML = variantOptions;
                
                const pilotOptions = allPilots.map(p => \`<option value="\${p.pilot_id}">\${p.pilot_callsign} (\${p.experience_levels_title})</option>\`).join('');
                document.getElementById('compat-pilot-select').innerHTML = pilotOptions;
                
                const missionOptions = allMissionTypes.map(m => \`<option value="\${m.id}">\${m.name}</option>\`).join('');
                document.getElementById('lance-mission-select').innerHTML = missionOptions;
                
            } catch (error) {
                console.error('Error loading tools:', error);
            }
        }

        async function calculateDPS() {
            const variantId = document.getElementById('dps-variant-select').value;
            const resultDiv = document.getElementById('dps-result');
            
            resultDiv.innerHTML = '<div class="loading">Calculating</div>';
            
            try {
                const [dpsData, variant] = await Promise.all([
                    fetch(API_BASE + '/variants/' + variantId + '/dps').then(r => r.json()),
                    fetch(API_BASE + '/variants/' + variantId).then(r => r.json())
                ]);
                
                const dps = parseFloat(dpsData.dps);
                const maxDPS = 100; // Approximate max for display
                const percentage = Math.min((dps / maxDPS) * 100, 100);
                
                resultDiv.innerHTML = \`
                    <div class="result-box">
                        <h4>🎯 DPS Analysis for \${variant.variant_name}</h4>
                        <div style="margin: 20px 0;">
                            <div class="dps-bar" style="width: \${percentage}%;"></div>
                        </div>
                        <p><span class="metric-label">Sustainable DPS:</span> <strong style="font-size: 1.5em; color: var(--primary);">\${dps.toFixed(2)}</strong></p>
                        <p style="margin-top: 10px; color: #64748b;">This accounts for heat management and weapon cooling.</p>
                    </div>
                \`;
            } catch (error) {
                resultDiv.innerHTML = '<div class="error">⚠️ Error: ' + error.message + '</div>';
            }
        }

        async function checkCompatibility() {
            const pilotId = document.getElementById('compat-pilot-select').value;
            const variantId = document.getElementById('compat-mech-select').value;
            const resultDiv = document.getElementById('compat-result');
            
            resultDiv.innerHTML = '<div class="loading">Checking</div>';
            
            try {
                const data = await fetch(API_BASE + '/compatibility/' + pilotId + '/' + variantId).then(r => r.json());
                const isCompatible = data.compatibility === 'COMPATIBLE';
                
                resultDiv.innerHTML = \`
                    <div class="compatibility-check">
                        <div class="compatibility-result \${isCompatible ? 'compatible' : 'incompatible'}">
                            \${isCompatible ? '✓ COMPATIBLE' : '✗ ' + data.compatibility}
                        </div>
                    </div>
                \`;
            } catch (error) {
                resultDiv.innerHTML = '<div class="error">⚠️ Error: ' + error.message + '</div>';
            }
        }

        async function estimateRepair() {
            const variantId = document.getElementById('repair-variant-select').value;
            const damagePercent = document.getElementById('damage-percent').value;
            const resultDiv = document.getElementById('repair-result');
            
            resultDiv.innerHTML = '<div class="loading">Calculating</div>';
            
            try {
                const response = await fetch(API_BASE + '/repair-estimate', {
                    method: 'POST',
                    headers: { 'Content-Type': 'application/json' },
                    body: JSON.stringify({ variant_id: variantId, damage_percent: damagePercent })
                });
                const data = await response.json();
                
                resultDiv.innerHTML = \`
                    <div class="result-box">
                        <h4>💰 Repair Cost Estimate</h4>
                        <p><span class="metric-label">Damage Level:</span> <strong>\${damagePercent}%</strong></p>
                        <p style="margin-top: 15px;"><span class="metric-label">Estimated Cost:</span></p>
                        <p style="font-size: 2em; color: var(--primary); font-weight: 700; margin: 10px 0;">\${data.cost.toLocaleString()} C-Bills</p>
                    </div>
                \`;
            } catch (error) {
                resultDiv.innerHTML = '<div class="error">⚠️ Error: ' + error.message + '</div>';
            }
        }

        async function getLanceRecommendation() {
            const missionTypeId = document.getElementById('lance-mission-select').value;
            const resultDiv = document.getElementById('lance-result');
            
            resultDiv.innerHTML = '<div class="loading">Analyzing optimal lance composition</div>';
            
            try {
                const data = await fetch(API_BASE + '/lance-recommendation/' + missionTypeId).then(r => r.json());
                
                resultDiv.innerHTML = \`
                    <div class="result-box">
                        <h4>🎖️ Recommended Lance Composition</h4>
                        <div class="lance-grid">
                            <div class="lance-slot">
                                <h4>Position 1</h4>
                                <div class="weight-class">\${data.position1}</div>
                            </div>
                            <div class="lance-slot">
                                <h4>Position 2</h4>
                                <div class="weight-class">\${data.position2}</div>
                            </div>
                            <div class="lance-slot">
                                <h4>Position 3</h4>
                                <div class="weight-class">\${data.position3}</div>
                            </div>
                            <div class="lance-slot">
                                <h4>Position 4</h4>
                                <div class="weight-class">\${data.position4}</div>
                            </div>
                        </div>
                        <p style="margin-top: 15px; color: #64748b;">Deploy mechs according to these weight classes for optimal mission success.</p>
                    </div>
                \`;
            } catch (error) {
                resultDiv.innerHTML = '<div class="error">⚠️ Error: ' + error.message + '</div>';
            }
        }

        async function getMechHoroscope() {
            const variantId = document.getElementById('horoscope-variant-select').value;
            const resultDiv = document.getElementById('horoscope-result');
            
            resultDiv.innerHTML = '<div class="loading">Consulting the cosmic forces</div>';
            
            try {
                const data = await fetch(API_BASE + '/mech-horoscope/' + variantId).then(r => r.json());
                
                resultDiv.innerHTML = \`
                    <div class="horoscope-box">
                        \${data.horoscope}
                    </div>
                \`;
            } catch (error) {
                resultDiv.innerHTML = '<div class="error">⚠️ Error: ' + error.message + '</div>';
            }
        }

        async function loadRepairs() {
            const container = document.getElementById('repairs-list');
            container.innerHTML = '<div class="loading">Loading repair bay status</div>';
            
            try {
                const repairs = await fetch(API_BASE + '/repairs').then(r => r.json());
                
                if (repairs.length === 0) {
                    container.innerHTML = '<div class="card"><p style="color: #10b981; font-weight: 600;">All mechs operational - no repairs needed!</p></div>';
                } else {
                    // Build table rows with cost estimation
                    let tableRows = '';
                    for (const r of repairs) {
                        try {
                            const costResponse = await fetch(API_BASE + '/repair-estimate', {
                                method: 'POST',
                                headers: { 'Content-Type': 'application/json' },
                                body: JSON.stringify({ variant_id: r.variant_id, damage_percent: 50 })
                            });
                            const costData = await costResponse.json();
                            const cost = costData.cost || 0;
                            
                            tableRows += '<tr>' +
                                '<td>' + r.mech_name + '</td>' +
                                '<td><strong>' + r.variant_name + '</strong></td>' +
                                '<td><span class="badge badge-warning">' + r.time_to_finish + ' hours</span></td>' +
                                '<td><span class="metric">' + cost.toLocaleString() + ' C-Bills</span></td>' +
                                '</tr>';
                        } catch (costError) {
                            tableRows += '<tr>' +
                                '<td>' + r.mech_name + '</td>' +
                                '<td><strong>' + r.variant_name + '</strong></td>' +
                                '<td><span class="badge badge-warning">' + r.time_to_finish + ' hours</span></td>' +
                                '<td><span class="metric">N/A</span></td>' +
                                '</tr>';
                        }
                    }
                    
                    container.innerHTML = '<table><thead><tr><th>Mech</th><th>Variant</th><th>Time Remaining</th><th>Est. Cost (50% dmg)</th></tr></thead><tbody>' +
                        tableRows +
                        '</tbody></table>';
                }
            } catch (error) {
                container.innerHTML = '<div class="error">Error loading repairs: ' + error.message + '</div>';
            }
        }

        async function loadAuditLog() {
            const container = document.getElementById('audit-list');
            container.innerHTML = '<div class="loading">Loading audit trail</div>';
            
            try {
                const audit = await fetch(API_BASE + '/audit/recent').then(r => r.json());
                
                if (audit.length === 0) {
                    container.innerHTML = '<p style="color: #64748b;">No recent audit events</p>';
                } else {
                    container.innerHTML = '<table><thead><tr><th>Time</th><th>User</th><th>Table</th><th>Action</th><th>Description</th></tr></thead><tbody>' +
                        audit.map(a => \`
                            <tr>
                                <td>\${new Date(a.changed_at || a.event_time).toLocaleString()}</td>
                                <td><span class="badge badge-info">\${a.user}</span></td>
                                <td>\${a.table_name || a.target}</td>
                                <td><span class="badge badge-warning">\${a.operation_type || a.action}</span></td>
                                <td>\${a.change_description || a.details || 'N/A'}</td>
                            </tr>
                        \`).join('') +
                        '</tbody></table>';
                }
            } catch (error) {
                container.innerHTML = '<div class="error">⚠️ Error loading audit log: ' + error.message + '</div>';
            }
        }

        async function loadSecurityChecklist() {
            const container = document.getElementById('security-list');
            container.innerHTML = '<div class="loading">Loading security compliance status</div>';
            
            try {
                const checklist = await fetch(API_BASE + '/security/checklist').then(r => r.json());
                
                const categories = {};
                checklist.forEach(item => {
                    if (!categories[item.check_category]) {
                        categories[item.check_category] = [];
                    }
                    categories[item.check_category].push(item);
                });
                
                let html = '';
                for (const [category, items] of Object.entries(categories)) {
                    const compliantCount = items.filter(i => i.is_compliant).length;
                    const totalCount = items.length;
                    const percentage = Math.round((compliantCount / totalCount) * 100);
                    
                    let statusColor = percentage === 100 ? '#10b981' : percentage >= 75 ? '#f59e0b' : '#ef4444';
                    
                    html += \`
                        <div class="card" style="border-left-color: \${statusColor};">
                            <h3>\${category} <span style="color: \${statusColor};">(\${compliantCount}/\${totalCount} - \${percentage}%)</span></h3>
                            <table>
                                <thead>
                                    <tr>
                                        <th style="width: 80px;">Status</th>
                                        <th>Security Check</th>
                                        <th style="width: 150px;">Last Verified</th>
                                    </tr>
                                </thead>
                                <tbody>
                                    \${items.map(item => \`
                                        <tr>
                                            <td style="text-align: center;">
                                                \${item.is_compliant 
                                                    ? '<span style="color: #10b981; font-size: 1.5em;">✓</span>' 
                                                    : '<span style="color: #ef4444; font-size: 1.5em;">✗</span>'}
                                            </td>
                                            <td>\${item.check_item}</td>
                                            <td>\${item.last_verified ? new Date(item.last_verified).toLocaleDateString() : '<span style="color: #ef4444;">Never</span>'}</td>
                                        </tr>
                                    \`).join('')}
                                </tbody>
                            </table>
                        </div>
                    \`;
                }
                
                container.innerHTML = html;
            } catch (error) {
                container.innerHTML = '<div class="error">⚠️ Error loading security checklist: ' + error.message + '</div>';
            }
        }

        // Load overview on page load
        loadOverview();
    </script>
</body>
</html>
  `);
});

// Start server
app.listen(APP_PORT, APP_HOST, () => {
  console.log(`
╔══════════════════════════════════════════╗
║  MechWarrior Database Server Running     ║
║  Port: ${APP_PORT}                            ║
║  Host: ${APP_HOST}                       ║
║  Environment: ${NODE_ENV}                ║
║  Database: ${DB_HOST}:${DB_PORT}         ║
║  SSL: ${DB_SSL ? 'Enabled' : 'Disabled'}                      ║
╚══════════════════════════════════════════╝
  `);
});

// Graceful shutdown
process.on('SIGTERM', async () => {
  console.log('SIGTERM signal received: closing HTTP server');
  await pool.end();
  process.exit(0);
});

process.on('SIGINT', async () => {
  console.log('SIGINT signal received: closing HTTP server');
  await pool.end();
  process.exit(0);
});
