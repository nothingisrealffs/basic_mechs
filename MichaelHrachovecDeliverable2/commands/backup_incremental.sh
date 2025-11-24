#!/bin/bash
# Incremental Database Backup Script (Binary Logs)
# mhrachov_2_db - Daily Incremental Backup
# Usage: ./backup_incremental.sh

# ========================================
# CONFIGURATION
# ========================================

DB_NAME="mhrachov_2_db"
DB_USER="dba_backup"
DB_PASS="Backup_Secure_P@ss_2024!"
DB_HOST="localhost"

# Backup directory structure
BACKUP_ROOT="/var/backups/mysql/mechwarrior"
INCREMENTAL_BACKUP_DIR="${BACKUP_ROOT}/incremental"
LOG_DIR="${BACKUP_ROOT}/logs"

# Retention settings
INCREMENTAL_RETENTION_DAYS=7  # Keep incremental backups for 7 days

# Timestamp
TIMESTAMP=$(date +%Y%m%d_%H%M%S)
LOG_FILE="${LOG_DIR}/backup_incremental_${TIMESTAMP}.log"

# Email notification
ADMIN_EMAIL="admin@example.com"
SEND_EMAIL=false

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

create_directories() {
    mkdir -p "$INCREMENTAL_BACKUP_DIR"
    mkdir -p "$LOG_DIR"
    chmod 700 "$BACKUP_ROOT"
}

check_binlog_enabled() {
    # Check if binary logging is enabled
    BINLOG_STATUS=$(mysql --host="$DB_HOST" --user="$DB_USER" --password="$DB_PASS" \
        -e "SHOW VARIABLES LIKE 'log_bin';" -s -N | awk '{print $2}')
    
    if [ "$BINLOG_STATUS" != "ON" ]; then
        log_message "ERROR: Binary logging is not enabled"
        log_message "To enable: Add 'log-bin=mysql-bin' and 'server-id=1' to my.cnf and restart MySQL"
        return 1
    fi
    
    log_message "Binary logging is enabled"
    return 0
}

flush_logs() {
    # Flush binary logs to rotate to a new file
    log_message "Flushing binary logs..."
    mysql --host="$DB_HOST" --user="$DB_USER" --password="$DB_PASS" \
        -e "FLUSH BINARY LOGS;" 2>>"$LOG_FILE"
    
    if [ $? -eq 0 ]; then
        log_message "Binary logs flushed successfully"
        return 0
    else
        log_message "ERROR: Failed to flush binary logs"
        return 1
    fi
}

get_binlog_files() {
    # Get list of binary log files
    mysql --host="$DB_HOST" --user="$DB_USER" --password="$DB_PASS" \
        -e "SHOW BINARY LOGS;" -s -N | awk '{print $1}'
}

backup_binlogs() {
    local backup_dir="${INCREMENTAL_BACKUP_DIR}/${TIMESTAMP}"
    mkdir -p "$backup_dir"
    
    log_message "Backing up binary logs to: ${backup_dir}"
    
    # Get MySQL data directory
    DATADIR=$(mysql --host="$DB_HOST" --user="$DB_USER" --password="$DB_PASS" \
        -e "SHOW VARIABLES LIKE 'datadir';" -s -N | awk '{print $2}')
    
    # Copy binary logs
    local copied_count=0
    for binlog in $(get_binlog_files); do
        # Don't copy the currently active binlog (it's still being written to)
        CURRENT_BINLOG=$(mysql --host="$DB_HOST" --user="$DB_USER" --password="$DB_PASS" \
            -e "SHOW MASTER STATUS;" -s -N | awk '{print $1}')
        
        if [ "$binlog" != "$CURRENT_BINLOG" ]; then
            cp "${DATADIR}${binlog}" "${backup_dir}/" 2>>"$LOG_FILE"
            if [ $? -eq 0 ]; then
                log_message "Copied: ${binlog}"
                ((copied_count++))
            else
                log_message "ERROR: Failed to copy ${binlog}"
            fi
        fi
    done
    
    # Compress the backup directory
    tar -czf "${backup_dir}.tar.gz" -C "$INCREMENTAL_BACKUP_DIR" "${TIMESTAMP}" 2>>"$LOG_FILE"
    
    if [ $? -eq 0 ]; then
        log_message "Compressed incremental backup created: ${backup_dir}.tar.gz"
        rm -rf "$backup_dir"  # Remove uncompressed directory
        
        # Create index file with backup info
        echo "Backup Date: $(date)" > "${backup_dir}.info"
        echo "Binary Logs Backed Up: ${copied_count}" >> "${backup_dir}.info"
        echo "Files:" >> "${backup_dir}.info"
        tar -tzf "${backup_dir}.tar.gz" >> "${backup_dir}.info"
        
        return 0
    else
        log_message "ERROR: Failed to compress backup"
        return 1
    fi
}

cleanup_old_backups() {
    log_message "Cleaning up incremental backups older than ${INCREMENTAL_RETENTION_DAYS} days..."
    find "$INCREMENTAL_BACKUP_DIR" -name "*.tar.gz" -type f -mtime +${INCREMENTAL_RETENTION_DAYS} -delete
    find "$INCREMENTAL_BACKUP_DIR" -name "*.info" -type f -mtime +${INCREMENTAL_RETENTION_DAYS} -delete
    log_message "Cleanup completed"
}

# ========================================
# MAIN BACKUP PROCESS
# ========================================

log_message "=========================================="
log_message "Starting incremental backup (binary logs)"
log_message "Database: ${DB_NAME}"
log_message "=========================================="

# Pre-flight checks
create_directories

if ! check_binlog_enabled; then
    log_message "Incremental backup aborted - binary logging not enabled"
    send_notification "Incremental Backup Failed" "Binary logging is not enabled"
    exit 1
fi

# Flush logs to prepare for backup
if ! flush_logs; then
    log_message "Failed to flush binary logs"
    send_notification "Incremental Backup Failed" "Could not flush binary logs"
    exit 1
fi

# Wait a moment for flush to complete
sleep 2

# Backup binary logs
START_TIME=$(date +%s)

if backup_binlogs; then
    END_TIME=$(date +%s)
    DURATION=$((END_TIME - START_TIME))
    
    log_message "Incremental backup completed in ${DURATION} seconds"
    
    # Get backup size
    BACKUP_FILE="${INCREMENTAL_BACKUP_DIR}/${TIMESTAMP}.tar.gz"
    if [ -f "$BACKUP_FILE" ]; then
        BACKUP_SIZE=$(du -h "$BACKUP_FILE" | cut -f1)
        log_message "Backup size: ${BACKUP_SIZE}"
    fi
    
    # Cleanup old backups
    cleanup_old_backups
    
    log_message "Incremental backup process completed successfully"
    send_notification "Incremental Backup Successful" "Incremental backup completed: ${BACKUP_FILE}"
    
    exit 0
else
    log_message "ERROR: Incremental backup failed"
    send_notification "Incremental Backup Failed" "Failed to backup binary logs"
    exit 1
fi