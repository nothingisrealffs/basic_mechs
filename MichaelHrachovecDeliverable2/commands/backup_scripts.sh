#!/bin/bash
# Full Database Backup Script
# mhrachov_2_db - Weekly Full Backup
# Usage: ./backup_full.sh

# ========================================
# CONFIGURATION
# ========================================

DB_NAME="mhrachov_2_db"
DB_USER="dba_backup"
DB_PASS="Backup_Secure_P@ss_2024!"
DB_HOST="localhost"

# Backup directory structure
BACKUP_ROOT="/var/backups/mysql/mechwarrior"
FULL_BACKUP_DIR="${BACKUP_ROOT}/full"
LOG_DIR="${BACKUP_ROOT}/logs"

# Retention settings
FULL_RETENTION_DAYS=30  # Keep full backups for 30 days

# Timestamp for backup file
TIMESTAMP=$(date +%Y%m%d_%H%M%S)
BACKUP_FILE="${FULL_BACKUP_DIR}/${DB_NAME}_full_${TIMESTAMP}.sql.gz"
LOG_FILE="${LOG_DIR}/backup_full_${TIMESTAMP}.log"

# Email notification settings (optional)
ADMIN_EMAIL="admin@example.com"
SEND_EMAIL=false  # Set to true to enable email notifications

# ========================================
# FUNCTIONS
# ========================================

log_message() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" | tee -a "$LOG_FILE"
}

send_notification() {
    if [ "$SEND_EMAIL" = true ]; then
        echo "$2" | mail -s "$1" "$ADMIN_EMAIL"
    fi
}

check_disk_space() {
    # Check if we have at least 1GB free space
    FREE_SPACE=$(df "$BACKUP_ROOT" | awk 'NR==2 {print $4}')
    if [ "$FREE_SPACE" -lt 1048576 ]; then
        log_message "ERROR: Insufficient disk space. Free space: ${FREE_SPACE}KB"
        send_notification "Backup Failed - Disk Space" "Insufficient disk space for backup"
        exit 1
    fi
}

create_directories() {
    mkdir -p "$FULL_BACKUP_DIR"
    mkdir -p "$LOG_DIR"
    chmod 700 "$BACKUP_ROOT"
}

verify_backup() {
    local backup_file=$1
    
    # Check if file exists and has size > 0
    if [ ! -s "$backup_file" ]; then
        log_message "ERROR: Backup file is empty or does not exist"
        return 1
    fi
    
    # Verify gzip integrity
    if ! gunzip -t "$backup_file" 2>/dev/null; then
        log_message "ERROR: Backup file is corrupted (gzip test failed)"
        return 1
    fi
    
    # Check file size (should be at least 10KB for this database)
    local file_size=$(stat -f%z "$backup_file" 2>/dev/null || stat -c%s "$backup_file" 2>/dev/null)
    if [ "$file_size" -lt 10240 ]; then
        log_message "WARNING: Backup file seems too small (${file_size} bytes)"
        return 1
    fi
    
    log_message "Backup verification successful (${file_size} bytes)"
    return 0
}

cleanup_old_backups() {
    log_message "Cleaning up backups older than ${FULL_RETENTION_DAYS} days..."
    find "$FULL_BACKUP_DIR" -name "*.sql.gz" -type f -mtime +${FULL_RETENTION_DAYS} -delete
    log_message "Cleanup completed"
}

# ========================================
# MAIN BACKUP PROCESS
# ========================================

log_message "=========================================="
log_message "Starting full database backup"
log_message "Database: ${DB_NAME}"
log_message "=========================================="

# Pre-flight checks
create_directories
check_disk_space

# Start backup
log_message "Creating full backup..."
START_TIME=$(date +%s)

# Perform full database dump with options:
# --single-transaction: Consistent backup without locking tables
# --routines: Include stored procedures and functions
# --triggers: Include triggers
# --events: Include scheduled events
# --hex-blob: More efficient binary data storage
# --add-drop-database: Add DROP DATABASE statement
# --databases: Include CREATE DATABASE statement

mysqldump \
    --host="$DB_HOST" \
    --user="$DB_USER" \
    --password="$DB_PASS" \
    --single-transaction \
    --routines \
    --triggers \
    --events \
    --hex-blob \
    --add-drop-database \
    --databases "$DB_NAME" \
    2>>"$LOG_FILE" | gzip > "$BACKUP_FILE"

DUMP_EXIT_CODE=$?

END_TIME=$(date +%s)
DURATION=$((END_TIME - START_TIME))

if [ $DUMP_EXIT_CODE -eq 0 ]; then
    log_message "Backup dump completed successfully in ${DURATION} seconds"
    
    # Verify backup integrity
    if verify_backup "$BACKUP_FILE"; then
        log_message "Backup completed and verified: ${BACKUP_FILE}"
        
        # Get backup file size for logging
        BACKUP_SIZE=$(du -h "$BACKUP_FILE" | cut -f1)
        log_message "Backup size: ${BACKUP_SIZE}"
        
        # Cleanup old backups
        cleanup_old_backups
        
        # Create a "latest" symlink for easy access
        ln -sf "$BACKUP_FILE" "${FULL_BACKUP_DIR}/${DB_NAME}_full_latest.sql.gz"
        
        log_message "Full backup process completed successfully"
        send_notification "Backup Successful" "Full backup completed: ${BACKUP_FILE} (${BACKUP_SIZE})"
        
        exit 0
    else
        log_message "ERROR: Backup verification failed"
        send_notification "Backup Failed - Verification" "Backup file failed verification: ${BACKUP_FILE}"
        exit 1
    fi
else
    log_message "ERROR: Backup dump failed with exit code ${DUMP_EXIT_CODE}"
    send_notification "Backup Failed - Dump Error" "mysqldump failed with exit code ${DUMP_EXIT_CODE}"
    exit 1
fi