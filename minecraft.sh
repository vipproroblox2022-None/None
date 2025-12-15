#!/bin/bash
# minecraft.sh - Complete Minecraft Server Management Script
# Usage: ./minecraft.sh {start|stop|restart|status|backup|update|console}

### CONFIGURATION - EDIT THESE VALUES ###
SERVER_DIR="/home/minecraft/server"      # Server installation directory
SERVER_JAR="server.jar"                  # Your server jar filename
SCREEN_NAME="minecraft"                  # Screen session name (for basic version)
USE_TMUX=false                          # Set to true for tmux version
MIN_RAM="1G"                            # Minimum RAM allocation
MAX_RAM="4G"                            # Maximum RAM allocation
BACKUP_DIR="/home/minecraft/backups"    # Backup directory
WORLD_NAME="world"                      # World folder name
BACKUP_RETENTION=7                      # Days to keep backups
JAVA_ARGS="-XX:+UseG1GC -XX:+UnlockExperimentalVMOptions -XX:MaxGCPauseMillis=100"
LOG_FILE="$SERVER_DIR/server.log"       # Log file location

### FUNCTIONS ###

# Basic startup using screen
start_screen() {
    if screen -list | grep -q "$SCREEN_NAME"; then
        echo "Server is already running in screen session '$SCREEN_NAME'"
        return 1
    fi
    
    cd "$SERVER_DIR" || exit 1
    screen -dmS "$SCREEN_NAME" java -Xms$MIN_RAM -Xmx$MAX_RAM $JAVA_ARGS -jar "$SERVER_JAR" nogui
    echo "Started Minecraft server in screen session '$SCREEN_NAME'"
    echo "Attach to console with: screen -r $SCREEN_NAME"
}

# Advanced startup using tmux (from search results)
start_tmux() {
    if tmux has-session -t "$SCREEN_NAME" 2>/dev/null; then
        echo "Server is already running in tmux session '$SCREEN_NAME'"
        return 1
    fi
    
    cd "$SERVER_DIR" || exit 1
    tmux new-session -d -s "$SCREEN_NAME" "java -Xms$MIN_RAM -Xmx$MAX_RAM $JAVA_ARGS -jar '$SERVER_JAR' nogui"
    echo "Started Minecraft server in tmux session '$SCREEN_NAME'"
    echo "Attach to console with: tmux attach -t $SCREEN_NAME"
}

# Stop server gracefully
stop_server() {
    if [ "$USE_TMUX" = true ]; then
        if tmux has-session -t "$SCREEN_NAME" 2>/dev/null; then
            tmux send-keys -t "$SCREEN_NAME" "stop" Enter
            sleep 10
            if tmux has-session -t "$SCREEN_NAME" 2>/dev/null; then
                tmux kill-session -t "$SCREEN_NAME"
                echo "Forcefully stopped tmux session"
            else
                echo "Server stopped gracefully"
            fi
        else
            echo "No active tmux session found"
        fi
    else
        if screen -list | grep -q "$SCREEN_NAME"; then
            screen -S "$SCREEN_NAME" -X stuff "stop$(printf \\r)"
            sleep 10
            if screen -list | grep -q "$SCREEN_NAME"; then
                screen -S "$SCREEN_NAME" -X quit
                echo "Forcefully stopped screen session"
            else
                echo "Server stopped gracefully"
            fi
        else
            echo "No active screen session found"
        fi
    fi
}

# Auto-restart loop (from search results)
auto_restart_loop() {
    cd "$SERVER_DIR" || exit 1
    echo "Starting auto-restart loop. Press Ctrl+C to stop."
    
    while true; do
        echo "$(date): Starting server..."
        java -Xms$MIN_RAM -Xmx$MAX_RAM $JAVA_ARGS -jar "$SERVER_JAR" nogui
        EXIT_CODE=$?
        echo "$(date): Server stopped with exit code $EXIT_CODE"
        
        if [ $EXIT_CODE -eq 0 ] || [ $EXIT_CODE -eq 130 ]; then
            echo "Clean exit or manual stop. Not restarting."
            break
        fi
        
        echo "Restarting in 10 seconds... Press Ctrl+C to abort"
        sleep 10
    done
}

# Backup function
backup_world() {
    mkdir -p "$BACKUP_DIR"
    TIMESTAMP=$(date +"%Y%m%d_%H%M%S")
    BACKUP_FILE="$BACKUP_DIR/world_backup_$TIMESTAMP.tar.gz"
    
    if [ -d "$SERVER_DIR/$WORLD_NAME" ]; then
        # Send save command to server if running
        if [ "$USE_TMUX" = true ] && tmux has-session -t "$SCREEN_NAME" 2>/dev/null; then
            tmux send-keys -t "$SCREEN_NAME" "save-all" Enter
            sleep 5
        elif screen -list | grep -q "$SCREEN_NAME"; then
            screen -S "$SCREEN_NAME" -X stuff "save-all$(printf \\r)"
            sleep 5
        fi
        
        tar -czf "$BACKUP_FILE" -C "$SERVER_DIR" "$WORLD_NAME"
        echo "Backup created: $BACKUP_FILE"
        
        # Clean old backups
        find "$BACKUP_DIR" -name "world_backup_*.tar.gz" -mtime +$BACKUP_RETENTION -delete
        echo "Cleaned backups older than $BACKUP_RETENTION days"
    else
        echo "World directory not found: $SERVER_DIR/$WORLD_NAME"
        return 1
    fi
}

# Status check
check_status() {
    if [ "$USE_TMUX" = true ]; then
        if tmux has-session -t "$SCREEN_NAME" 2>/dev/null; then
            echo "✓ Server is running in tmux session: $SCREEN_NAME"
            # Check if process is responsive
            if tmux send-keys -t "$SCREEN_NAME" "list" Enter 2>&1 | grep -q "error"; then
                echo "⚠  Session exists but may not be responsive"
            fi
        else
            echo "✗ Server is not running (tmux)"
        fi
    else
        if screen -list | grep -q "$SCREEN_NAME"; then
            echo "✓ Server is running in screen session: $SCREEN_NAME"
        else
            echo "✗ Server is not running (screen)"
        fi
    fi
    
    # Check memory usage
    if pgrep -f "$SERVER_JAR" > /dev/null; then
        PID=$(pgrep -f "$SERVER_JAR")
        MEM_USAGE=$(ps -o rss= -p "$PID" | awk '{printf "%.1f", $1/1024}')
        echo "📊 Memory usage: ${MEM_USAGE}MB"
    fi
}

# Update server jar (simple version)
update_server() {
    echo "Warning: Update function requires manual implementation"
    echo "Place new server.jar in $SERVER_DIR and run backup first"
    echo "Suggested update process:"
    echo "1. ./minecraft.sh backup"
    echo "2. ./minecraft.sh stop"
    echo "3. Replace server.jar with new version"
    echo "4. ./minecraft.sh start"
}

# Attach to console
attach_console() {
    if [ "$USE_TMUX" = true ]; then
        if tmux has-session -t "$SCREEN_NAME" 2>/dev/null; then
            echo "Attaching to tmux session. Detach with: Ctrl+B then D"
            tmux attach -t "$SCREEN_NAME"
        else
            echo "No active tmux session found"
        fi
    else
        if screen -list | grep -q "$SCREEN_NAME"; then
            echo "Attaching to screen session. Detach with: Ctrl+A then D"
            screen -r "$SCREEN_NAME"
        else
            echo "No active screen session found"
        fi
    fi
}

### MAIN LOGIC ###
case "$1" in
    start)
        if [ "$USE_TMUX" = true ]; then
            start_tmux
        else
            start_screen
        fi
        ;;
    stop)
        stop_server
        ;;
    restart)
        stop_server
        sleep 5
        if [ "$USE_TMUX" = true ]; then
            start_tmux
        else
            start_screen
        fi
        ;;
    status)
        check_status
        ;;
    backup)
        backup_world
        ;;
    update)
        update_server
        ;;
    console)
        attach_console
        ;;
    loop)
        auto_restart_loop
        ;;
    *)
        echo "Usage: $0 {start|stop|restart|status|backup|update|console|loop}"
        echo ""
        echo "Commands:"
        echo "  start     - Start server in background (screen/tmux)"
        echo "  stop      - Stop server gracefully"
        echo "  restart   - Restart server"
        echo "  status    - Check server status and memory usage"
        echo "  backup    - Create compressed world backup"
        echo "  update    - Show update instructions"
        echo "  console   - Attach to server console"
        echo "  loop      - Run with auto-restart (foreground)"
        echo ""
        echo "Configuration:"
        echo "  Edit USE_TMUX=true for tmux support"
        echo "  Server directory: $SERVER_DIR"
        echo "  Backup retention: $BACKUP_RETENTION days"
        exit 1
        ;;
esac

./minecraft.sh start