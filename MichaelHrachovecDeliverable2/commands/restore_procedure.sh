#!/bin/bash
# Database Restore Procedure
# mhrachov_2_db - Full and Point-in-Time Restore
# Usage: ./restore_procedure.sh [full|point-in-time]

# ========================================
# CONFIGURATION
# ========================================

DB_NAME="mhrachov_2_db"
DB_USER="root"  # Restore requires elevated privileges
DB_PASS="your_root_password"  # UPDATE THIS
DB_HOST="localhost"

BACKUP_ROOT="/var/backups/mysql/mechwarrior"
FULL_BACKUP_DIR="${BACKUP_ROOT}/full"
INCREMENTAL_BACKUP_DIR="${BACKUP_ROOT}/incremental"
LOG_DIR="${BACKUP_ROOT}/logs"
RESTORE_LOG="${LOG_DIR}/restore_$(date +%Y%m%d_%H%M%S).log"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# ========================================
# FUNCTIONS
# ========================================

log_message() {
    echo -e "[$(date '+%Y-%m-%d %H:%M:%S')] $1" | tee -a "$RESTORE_LOG"
}

error_exit() {
    echo -e "${RED}[ERROR] $1${NC}" | tee -a "$RESTORE_LOG"
    exit 1
}

warning_message() {
    echo -e "${YELLOW}[WARNING] $1${NC}" | tee -a "$RESTORE_LOG"
}

success_message() {
    echo -e "${GREEN}[SUCCESS] $1${NC}" | tee -a "$RESTORE_LOG"
}

confirm_action() {
    echo -e "${YELLOW}$1${NC}"
    read -p "Are you sure you want to continue? (yes/no): " -r
    if [[ ! $REPLY =~ ^[Yy][Ee][Ss]$ ]]; then
        log_message "Restore cancelled by user"
        exit 0
    fi
}

list_available_backups() {
    local backup_type=$1
    
    if [ "$backup_type" = "full" ]; then
        log_message "Available full backups:"
        ls -lh "$FULL_BACKUP_DIR"/*.sql.gz 2>/dev/null | awk '{print NR") " $9 " - " $5 " - " $6 " " $7 " " $8}'
    elif [ "$backup_type" = "incremental" ]; then
        log_message "Available incremental backups:"
        ls -lh "$INCREMENTAL_BACKUP_DIR"/*.tar.gz 2>/dev/null | awk '{print NR") " $9 " - " $5 " - " $6 " " $7 " " $8}'
    fi
}

select_backup_file() {
    local backup_type=$1
    local backup_dir=""
    local extension=""
    
    if [ "$backup_type" = "full" ]; then
        backup_dir="$FULL_BACKUP_DIR"
        extension="sql.gz"
    else
        backup_dir="$INCREMENTAL_BACKUP_DIR"
        extension="tar.gz"
    fi
    
    list_available_backups "$backup_type"
    
    echo ""
    read -p "Enter the number of the backup to restore (or 'latest' for most recent): " selection
    
    if [ "$selection" = "latest" ]; then
        SELECTED_BACKUP=$(ls -t "${backup_dir}"/*.${extension} 2>/dev/null | head -1)
    else
        SELECTED_BACKUP=$(ls -t "${backup_dir}"/*.${extension} 2>/dev/null | sed -n "${selection}p")
    fi
    
    if [ -z "$SELECTED_BACKUP" ] || [ ! -f "$SELECTED_BACKUP" ]; then
        error_exit "Invalid selection or backup file not found"
    fi
    
    log_message "Selected backup: $SELECTED_BACKUP"
    echo "$SELECTED_BACKUP"
}

stop_applications() {
    warning_message "Stopping applications that use the database..."
    log_message "Please ensure all applications are stopped before proceeding"
    
    # Example: Stop web application
    # systemctl stop mechwarrior-web
    
    read -p "Have you stopped all applications? (yes/no): " -r
    if [[ ! $REPLY =~ ^[Yy][Ee][Ss]$ ]]; then
        error_exit "Please stop all applications before restoring"
    fi
}

backup_current_database() {
    log_message "Creating safety backup of current database..."
    
    local safety_backup="${BACKUP_ROOT}/safety_backup_$(date +%Y%m%d_%H%M%S).sql.gz"
    
    mysqldump \
        --host="$DB_HOST" \
        --user="$DB_USER" \
        --password="$DB_PASS" \
        --single-transaction \
        --routines \
        --triggers \
        --events \
        --databases "$DB_NAME" | gzip > "$safety_backup"
    
    if [ $? -eq 0 ]; then
        success_message "Safety backup created: $safety_backup"
    else
        warning_message "Failed to create safety backup, but continuing..."
    fi
}

restore_full_backup() {
    local backup_file=$1
    
    log_message "=========================================="
    log_message "Starting FULL DATABASE RESTORE"
    log_message "Backup file: $backup_file"
    log_message "=========================================="
    
    confirm_action "WARNING: This will DROP and recreate the database, losing all current data!"
    
    stop_applications
    backup_current_database
    
    log_message "Dropping existing database..."
    mysql --host="$DB_HOST" --user="$DB_USER" --password="$DB_PASS" \
        -e "DROP DATABASE IF EXISTS ${DB_NAME};" 2>>"$RESTORE_LOG"
    
    log_message "Restoring database from backup..."
    START_TIME=$(date +%s)
    
    gunzip < "$backup_file" | mysql --host="$DB_HOST" --user="$DB_USER" --password="$DB_PASS" 2>>"$RESTORE_LOG"
    
    if [ $? -eq 0 ]; then
        END_TIME=$(date +%s)
        DURATION=$((END_TIME - START_TIME))
        
        success_message "Database restored successfully in ${DURATION} seconds"
        
        # Verify restoration
        verify_restore
        
        return 0
    else
        error_exit "Database restore failed! Check log: $RESTORE_LOG"
    fi
}

verify_restore() {
    log_message "Verifying database restoration..."
    
    # Check if database exists
    DB_EXISTS=$(mysql --host="$DB_HOST" --user="$DB_USER" --password="$DB_PASS" \
        -e "SHOW DATABASES LIKE '${DB_NAME}';" -s -N)
    
    if [ -z "$DB_EXISTS" ]; then
        error_exit "Database does not exist after restore!"
    fi
    
    # Check table count
    TABLE_COUNT=$(mysql --host="$DB_HOST" --user="$DB_USER" --password="$DB_PASS" \
        -D "$DB_NAME" -e "SHOW TABLES;" -s -N | wc -l)
    
    log_message "Tables found: $TABLE_COUNT"
    
    if [ "$TABLE_COUNT" -lt 10 ]; then
        warning_message "Table count seems low. Expected at least 10 tables."
    fi
    
    # Check key tables
    for table in pilots mechs variants battles; do
        ROW_COUNT=$(mysql --host="$DB_HOST" --user="$DB_USER" --password="$DB_PASS" \
            -D "$DB_NAME" -e "SELECT COUNT(*) FROM ${table};" -s -N 2>/dev/null)
        
        if [ $? -eq 0 ]; then
            log_message "Table '${table}': ${ROW_COUNT} rows"
        else
            warning_message "Table '${table}' missing or inaccessible"
        fi
    done
    
    success_message "Database verification completed"
}

restore_point_in_time() {
    log_message "=========================================="
    log_message "Starting POINT-IN-TIME RESTORE"
    log_message "=========================================="
    
    # Step 1: Restore latest full backup
    log_message "Step 1: Selecting full backup..."
    FULL_BACKUP=$(select_backup_file "full")
    
    restore_full_backup "$FULL_BACKUP"
    
    # Step 2: Apply incremental backups (binary logs)
    log_message "Step 2: Applying incremental backups..."
    
    list_available_backups "incremental"
    
    echo ""
    read -p "Apply incremental backups? (yes/no): " -r
    if [[ $REPLY =~ ^[Yy][Ee][Ss]$ ]]; then
        apply_incremental_backups
    fi
    
    success_message "Point-in-time restore completed"
}

apply_incremental_backups() {
    log_message "Applying binary logs..."
    
    # Ask for target date/time
    echo ""
    echo "Enter target restore point (leave blank for all logs):"
    read -p "Date/Time (YYYY-MM-DD HH:MM:SS): " target_datetime
    
    # Extract and apply binary logs
    for incremental in $(ls -t "$INCREMENTAL_BACKUP_DIR"/*.tar.gz 2>/dev/null); do
        log_message "Processing: $incremental"
        
        # Extract to temporary directory
        TEMP_DIR="${BACKUP_ROOT}/temp_restore"
        mkdir -p "$TEMP_DIR"
        tar -xzf "$incremental" -C "$TEMP_DIR"
        
        # Apply each binary log
        for binlog in $(find "$TEMP_DIR" -name "mysql-bin.*" | sort); do
            log_message "Applying binary log: $(basename $binlog)"
            
            if [ -n "$target_datetime" ]; then
                mysqlbinlog --stop-datetime="$target_datetime" "$binlog" | \
                    mysql --host="$DB_HOST" --user="$DB_USER" --password="$DB_PASS" "$DB_NAME" 2>>"$RESTORE_LOG"
            else
                mysqlbinlog "$binlog" | \
                    mysql --host="$DB_HOST" --user="$DB_USER" --password="$DB_PASS" "$DB_NAME" 2>>"$RESTORE_LOG"
            fi
            
            if [ $? -eq 0 ]; then
                log_message "Successfully applied: $(basename $binlog)"
            else
                warning_message "Failed to apply: $(basename $binlog)"
            fi
        done
        
        # Cleanup
        rm -rf "$TEMP_DIR"
    done
    
    success_message "All incremental backups applied"
}

show_usage() {
    echo "Database Restore Procedure"
    echo ""
    echo "Usage: $0 [full|point-in-time|verify]"
    echo ""
    echo "Options:"
    echo "  full           - Restore from latest full backup"
    echo "  point-in-time  - Restore full backup + apply binary logs"
    echo "  verify         - Verify current database state"
    echo ""
    echo "Examples:"
    echo "  $0 full"
    echo "  $0 point-in-time"
}

# ========================================
# MAIN SCRIPT
# ========================================

# Create log directory
mkdir -p "$LOG_DIR"

log_message "=========================================="
log_message "Database Restore Utility"
log_message "Database: ${DB_NAME}"
log_message "=========================================="

# Check if running as appropriate user
if [ "$EUID" -ne 0 ] && [ "$(whoami)" != "mysql" ]; then 
    warning_message "Not running as root or mysql user. Some operations may fail."
fi

# Parse command line arguments
case "$1" in
    full)
        BACKUP_FILE=$(select_backup_file "full")
        restore_full_backup "$BACKUP_FILE"
        ;;
    point-in-time)
        restore_point_in_time
        ;;
    verify)
        verify_restore
        ;;
    *)
        show_usage
        exit 1
        ;;
esac

log_message "=========================================="
log_message "Restore process completed"
log_message "Log file: $RESTORE_LOG"
log_message "=========================================="

exit 0