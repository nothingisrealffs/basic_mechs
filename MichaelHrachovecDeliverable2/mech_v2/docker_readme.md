# MechWarrior Database - Docker Deployment Guide

## Quick Start

### Prerequisites
- Database Server at 192.168.1.9 with MySQL/MariaDB installed
- Docker and Docker Compose installed on application server
- Network connectivity between Docker host and database server

---

## Step-by-Step Deployment

### Phase 1: Database Server Setup (192.168.1.9)

#### 1. Create Directory Structure
```bash
ssh user@192.168.1.9

sudo mkdir -p /opt/mechwarrior-db/{sql,backup-scripts,config,docs}
sudo mkdir -p /var/backups/mysql/mechwarrior/{full,incremental,logs}
```

#### 2. Upload SQL Files
```bash
# From your local machine, upload to database server
scp 01_schema_3nf_tables.sql user@192.168.1.9:/opt/mechwarrior-db/sql/
scp 02_data_3nf_inserts.sql user@192.168.1.9:/opt/mechwarrior-db/sql/
scp 03_variants_3nf_data.sql user@192.168.1.9:/opt/mechwarrior-db/sql/
scp 04_indexes_3nf_constraints.sql user@192.168.1.9:/opt/mechwarrior-db/sql/
scp 05_triggers_views_3nf.sql user@192.168.1.9:/opt/mechwarrior-db/sql/
scp 06_security_users_roles_REMOTE.sql user@192.168.1.9:/opt/mechwarrior-db/sql/
scp 11_ssl_security_config.sql user@192.168.1.9:/opt/mechwarrior-db/sql/

# Upload backup scripts
scp 07_backup_full.sh user@192.168.1.9:/opt/mechwarrior-db/backup-scripts/
scp 08_backup_incremental.sh user@192.168.1.9:/opt/mechwarrior-db/backup-scripts/
scp 09_restore_procedure.sh user@192.168.1.9:/opt/mechwarrior-db/backup-scripts/
```

#### 3. Configure MySQL for Remote Access
```bash
ssh user@192.168.1.9

sudo nano /etc/mysql/mysql.conf.d/mysqld.cnf
```

Add/modify these lines:
```ini
[mysqld]
# Allow remote connections
bind-address = 0.0.0.0

# Binary logging for backups
log-bin=mysql-bin
server-id=1
binlog_format=ROW
expire_logs_days=7
max_binlog_size=100M

# SSL/TLS
require_secure_transport=ON
ssl-ca=/var/lib/mysql/ca.pem
ssl-cert=/var/lib/mysql/server-cert.pem
ssl-key=/var/lib/mysql/server-key.pem

# Performance
max_connections=200
wait_timeout=28800
interactive_timeout=28800
```

#### 4. Generate SSL Certificates
```bash
sudo mysql_ssl_rsa_setup --datadir=/var/lib/mysql
sudo systemctl restart mysql
```

#### 5. Configure Firewall
```bash
# Allow MySQL from Docker host (adjust IP as needed)
sudo ufw allow from 192.168.1.0/24 to any port 3306

# Or allow from specific Docker host IP
# sudo ufw allow from <docker_host_ip> to any port 3306

sudo ufw reload
```

#### 6. Import Database Schema and Data
```bash
cd /opt/mechwarrior-db/sql

# Import in order
mysql -u root -p < 01_schema_3nf_tables.sql
mysql -u root -p < 02_data_3nf_inserts.sql
mysql -u root -p < 03_variants_3nf_data.sql
mysql -u root -p < 04_indexes_3nf_constraints.sql
mysql -u root -p < 05_triggers_views_3nf.sql
mysql -u root -p < 06_security_users_roles_REMOTE.sql
mysql -u root -p mhrachov_2_db < 11_ssl_security_config.sql
```

#### 7. Change Default Passwords
```bash
mysql -u root -p

ALTER USER 'app_service'@'%' IDENTIFIED BY 'your_new_strong_password_here';
FLUSH PRIVILEGES;
EXIT;
```

#### 8. Verify Remote Access
```bash
# Check user exists with SSL requirement
mysql -u root -p -e "SELECT user, host, ssl_type FROM mysql.user WHERE user='app_service';"

# Should show:
# +-------------+------+----------+
# | user        | host | ssl_type |
# +-------------+------+----------+
# | app_service | %    | ANY      |
# +-------------+------+----------+
```

#### 9. Setup Backup Scripts
```bash
cd /opt/mechwarrior-db/backup-scripts

# Make executable
chmod +x backup_full.sh backup_incremental.sh restore_procedure.sh

# Edit scripts to update passwords
nano backup_full.sh  # Update DB_PASS
nano backup_incremental.sh  # Update DB_PASS

# Test full backup
sudo ./backup_full.sh
```

#### 10. Schedule Backups
```bash
sudo crontab -e

# Add these lines:
0 2 * * 0 /opt/mechwarrior-db/backup-scripts/backup_full.sh
0 3 * * * /opt/mechwarrior-db/backup-scripts/backup_incremental.sh
```

---

### Phase 2: Docker Container Setup (Application Server)

#### 1. Create Project Directory
```bash
mkdir -p /opt/mechwarrior-docker/app
cd /opt/mechwarrior-docker
```

#### 2. Upload Docker Files
```bash
# From your local machine
scp Dockerfile user@docker_host:/opt/mechwarrior-docker/
scp docker-compose.yml user@docker_host:/opt/mechwarrior-docker/
scp .dockerignore user@docker_host:/opt/mechwarrior-docker/
scp .env.example user@docker_host:/opt/mechwarrior-docker/

# Upload application files
scp server.js user@docker_host:/opt/mechwarrior-docker/app/
scp package.json user@docker_host:/opt/mechwarrior-docker/app/
```

#### 3. Configure Environment Variables
```bash
cd /opt/mechwarrior-docker

# Copy example and edit
cp .env.example .env
nano .env
```

Update these critical values:
```env
DB_HOST=192.168.1.9
DB_PORT=3306
DB_USER=app_service
DB_PASSWORD=your_actual_password_here
DB_NAME=mhrachov_2_db
DB_SSL=true
NODE_ENV=production
APP_PORT=3000
```

#### 4. Test Database Connection
```bash
# Test from Docker host before building container
mysql -h 192.168.1.9 -u app_service -p --ssl-mode=REQUIRED mhrachov_2_db -e "SELECT 1;"

# Should return:
# +---+
# | 1 |
# +---+
# | 1 |
# +---+
```

#### 5. Build and Start Container
```bash
cd /opt/mechwarrior-docker

# Build the image
docker-compose build

# Start the container
docker-compose up -d

# Check logs
docker-compose logs -f
```

#### 6. Verify Application is Running
```bash
# Check container status
docker-compose ps

# Should show:
# NAME                 STATUS    PORTS
# mechwarrior-web      Up        0.0.0.0:3000->3000/tcp

# Test health endpoint
curl http://localhost:3000/health

# Should return:
# {"status":"healthy","database":"connected","timestamp":"..."}
```

#### 7. Test Web Interface
```bash
# From browser or curl
curl http://localhost:3000/api/mechs
curl http://localhost:3000/api/pilots
curl http://localhost:3000/api/battles

# Open in browser
# http://<docker_host_ip>:3000
```

---

## File Structure Summary

### Database Server (192.168.1.9)
```
/opt/mechwarrior-db/
├── sql/
│   ├── 01_schema_3nf_tables.sql
│   ├── 02_data_3nf_inserts.sql
│   ├── 03_variants_3nf_data.sql
│   ├── 04_indexes_3nf_constraints.sql
│   ├── 05_triggers_views_3nf.sql
│   ├── 06_security_users_roles_REMOTE.sql  ← Use this version!
│   └── 11_ssl_security_config.sql
├── backup-scripts/
│   ├── backup_full.sh
│   ├── backup_incremental.sh
│   └── restore_procedure.sh
└── docs/
    ├── 10_cron_schedule.txt
    └── 12_deployment_guide.md

/var/backups/mysql/mechwarrior/
├── full/
├── incremental/
└── logs/
```

### Docker Host (Application Server)
```
/opt/mechwarrior-docker/
├── app/
│   ├── server.js
│   └── package.json
├── Dockerfile
├── docker-compose.yml
├── .dockerignore
├── .env           ← Contains passwords - keep secure!
└── .env.example
```

---

## Troubleshooting

### Cannot Connect to Database

**Issue**: Container cannot connect to database at 192.168.1.9

**Solutions**:
```bash
# 1. Check network connectivity
ping 192.168.1.9

# 2. Check MySQL is listening
netstat -tlnp | grep 3306  # On database server

# 3. Check firewall
sudo ufw status  # On database server

# 4. Verify user exists
mysql -u root -p -e "SELECT user, host FROM mysql.user WHERE user='app_service';"

# 5. Test connection from Docker host
mysql -h 192.168.1.9 -u app_service -p --ssl-mode=REQUIRED mhrachov_2_db -e "SELECT 1;"

# 6. Check SSL certificates
mysql -u root -p -e "SHOW VARIABLES LIKE '%ssl%';"  # On database server
```

### SSL Connection Errors

**Issue**: SSL/TLS connection failing

**Solutions**:
```bash
# On database server, regenerate certificates
sudo rm /var/lib/mysql/*.pem
sudo mysql_ssl_rsa_setup --datadir=/var/lib/mysql
sudo chown mysql:mysql /var/lib/mysql/*.pem
sudo systemctl restart mysql

# Verify SSL is working
mysql -u root -p -e "SHOW STATUS LIKE 'Ssl_cipher';"
```

### Container Keeps Restarting

**Issue**: Docker container in restart loop

**Solutions**:
```bash
# Check logs
docker-compose logs mechwarrior-web

# Common issues:
# - Wrong database password in .env
# - Database host unreachable
# - Missing dependencies

# Stop and remove container
docker-compose down

# Rebuild from scratch
docker-compose build --no-cache
docker-compose up
```

### Permission Denied Errors

**Issue**: Database operations fail with permission errors

**Solutions**:
```bash
# Re-run grants on database server
mysql -u root -p < /opt/mechwarrior-db/sql/06_security_users_roles_REMOTE.sql

# Check grants
mysql -u root -p -e "SHOW GRANTS FOR 'app_service'@'%';"

# Flush privileges
mysql -u root -p -e "FLUSH PRIVILEGES;"
```

---

## Maintenance Tasks

### Update Application Code
```bash
cd /opt/mechwarrior-docker

# Stop container
docker-compose down

# Update server.js
nano app/server.js

# Rebuild and restart
docker-compose build
docker-compose up -d
```

### View Logs
```bash
# Container logs
docker-compose logs -f

# Database logs (on 192.168.1.9)
sudo tail -f /var/log/mysql/error.log

# Backup logs (on 192.168.1.9)
tail -f /var/backups/mysql/mechwarrior/logs/backup_*.log
```

### Backup Container Configuration
```bash
cd /opt/mechwarrior-docker

# Backup .env file (contains sensitive data)
sudo cp .env .env.backup.$(date +%Y%m%d)
sudo chmod 600 .env.backup.*
```

### Restore Database from Backup
```bash
# On database server (192.168.1.9)
cd /opt/mechwarrior-db/backup-scripts

# Interactive restore
sudo ./restore_procedure.sh point-in-time

# Or restore latest full backup
sudo ./restore_procedure.sh full
```

---

## Security Checklist

### Database Server (192.168.1.9)
- [ ] MySQL configured with `bind-address = 0.0.0.0`
- [ ] SSL/TLS certificates generated and configured
- [ ] Firewall allows MySQL port from Docker host only
- [ ] Strong password set for `app_service` user
- [ ] User `app_service@'%'` has SSL requirement
- [ ] Binary logging enabled for backups
- [ ] Backup scripts configured and scheduled
- [ ] Test restore completed successfully

### Docker Container
- [ ] `.env` file has correct database credentials
- [ ] `.env` file permissions set to 600
- [ ] `DB_SSL=true` in environment variables
- [ ] Container runs as non-root user
- [ ] Health checks configured
- [ ] Resource limits set
- [ ] Container logs to stdout/stderr
- [ ] No passwords in source code

---

## Performance Tuning

### Database Server
```sql
-- Check current connections
SHOW PROCESSLIST;

-- Check slow queries
SHOW VARIABLES LIKE 'slow_query_log';
SET GLOBAL slow_query_log = 'ON';

-- Optimize tables periodically
OPTIMIZE TABLE variants, mech_battles, battles;
```

### Docker Container
```yaml
# In docker-compose.yml, adjust resource limits
deploy:
  resources:
    limits:
      cpus: '2.0'      # Increase if needed
      memory: 1024M    # Increase if needed
```

---

## Monitoring

### Health Checks
```bash
# Check application health
curl http://localhost:3000/health

# Check database connectivity from container
docker exec mechwarrior-web node -e "const mysql = require('mysql2/promise'); mysql.createConnection({host:'192.168.1.9', user:'app_service', password:process.env.DB_PASSWORD, database:'mhrachov_2_db', ssl:{}}).then(c => {console.log('DB OK'); c.end();}).catch(e => console.error('DB FAIL:', e.message));"
```

### Database Metrics
```sql
-- On database server
SELECT * FROM recent_audit_activity;
SELECT * FROM security_checklist WHERE is_compliant = FALSE;
SHOW STATUS LIKE 'Threads_connected';
SHOW STATUS LIKE 'Uptime';
```

---

## Scaling

### Add More Containers
```yaml
# In docker-compose.yml
services:
  mechwarrior-web:
    deploy:
      replicas: 3  # Run 3 instances

  # Add load balancer
  nginx:
    image: nginx:alpine
    ports:
      - "80:80"
    volumes:
      - ./nginx.conf:/etc/nginx/nginx.conf
```

---

## Support

- **Database Issues**: Check `/var/log/mysql/error.log` on 192.168.1.9
- **Application Issues**: Run `docker-compose logs -f`
- **Network Issues**: Verify connectivity between hosts
- **Security Issues**: Review audit log via web interface

## Quick Reference Commands

```bash
# Docker
docker-compose up -d          # Start
docker-compose down           # Stop
docker-compose logs -f        # View logs
docker-compose ps             # Status
docker-compose restart        # Restart

# Database (on 192.168.1.9)
mysql -u root -p              # Login
systemctl status mysql        # Status
systemctl restart mysql       # Restart

# Backups (on 192.168.1.9)
sudo /opt/mechwarrior-db/backup-scripts/backup_full.sh
sudo /opt/mechwarrior-db/backup-scripts/backup_incremental.sh
```

---

**Last Updated**: November 2024  
**Version**: 1.0