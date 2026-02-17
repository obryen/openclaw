#!/bin/bash
# OpenClaw Control Script - Simple start/stop for OpenClaw Gateway

set -e

CLI="openclaw"
LOG_DIR="$HOME/.openclaw/logs"
PID_FILE="$LOG_DIR/gateway.pid"
PORT=18789

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

print_status() {
    echo -e "${GREEN}[STATUS]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

check_dependencies() {
    if ! command -v $CLI &> /dev/null; then
        print_error "OpenClaw CLI not found. Install with: pnpm install"
        exit 1
    fi
}

gateway_status() {
    if $CLI gateway status | grep -q "Gateway already running"; then
        return 0
    else
        return 1
    fi
}

telegram_status() {
    $CLI channels status --probe 2>/dev/null | grep -q "Telegram.*works"
}

webui_status() {
    curl -s -o /dev/null -w "%{http_code}" "http://127.0.0.1:$PORT/" 2>/dev/null | grep -q "200"
}

start_gateway() {
    print_status "Starting OpenClaw Gateway..."
    
    # Check if already running
    if gateway_status; then
        print_warning "Gateway is already running"
        return 0
    fi
    
    # Ensure service is installed
    $CLI gateway install
    
    # Start gateway in background
    nohup $CLI gateway run --port $PORT --bind loopback --force > "$LOG_DIR/gateway-startup.log" 2>&1 &
    local PID=$!
    echo $PID > "$PID_FILE"
    
    # Wait for startup
    print_status "Waiting for gateway to start (10 seconds)..."
    sleep 10
    
    # Verify
    if gateway_status && webui_status; then
        print_status "Gateway started successfully on http://127.0.0.1:$PORT"
        print_status "Web UI accessible at: http://127.0.0.1:$PORT"
        print_status "Telegram bot: @jarvis_warthog_bot"
        return 0
    else
        print_error "Gateway may have failed to start. Check logs: $LOG_DIR/gateway-startup.log"
        return 1
    fi
}

stop_gateway() {
    print_status "Stopping OpenClaw Gateway..."
    
    # Stop via CLI
    $CLI gateway stop 2>/dev/null || true
    
    # Kill any remaining process
    if [ -f "$PID_FILE" ]; then
        local PID=$(cat "$PID_FILE")
        kill -9 $PID 2>/dev/null || true
        rm -f "$PID_FILE"
    fi
    
    # Kill any openclaw-gateway processes
    pkill -9 -f "openclaw-gateway" 2>/dev/null || true
    
    sleep 2
    
    if ! gateway_status; then
        print_status "Gateway stopped successfully"
        return 0
    else
        print_warning "Gateway may still be running"
        return 1
    fi
}

restart_gateway() {
    stop_gateway
    sleep 3
    start_gateway
}

status_gateway() {
    print_status "Checking OpenClaw status..."
    
    echo "=== Gateway Status ==="
    $CLI gateway status 2>/dev/null || echo "Gateway status check failed"
    
    echo ""
    echo "=== Channel Status ==="
    $CLI channels status --probe 2>/dev/null || echo "Channel status check failed"
    
    echo ""
    echo "=== Web UI ==="
    if webui_status; then
        echo "Web UI: http://127.0.0.1:$PORT (accessible)"
    else
        echo "Web UI: Not reachable"
    fi
    
    echo ""
    echo "=== Telegram ==="
    if telegram_status; then
        echo "Telegram: Connected and ready"
    else
        echo "Telegram: Not connected or needs setup"
    fi
}

case "$1" in
    start)
        check_dependencies
        start_gateway
        ;;
    stop)
        check_dependencies
        stop_gateway
        ;;
    restart)
        check_dependencies
        restart_gateway
        ;;
    status)
        check_dependencies
        status_gateway
        ;;
    wake)
        check_dependencies
        start_gateway
        echo "OpenClaw is awake! Send a message to @jarvis_warthog_bot on Telegram"
        ;;
    sleep)
        check_dependencies
        stop_gateway
        echo "OpenClaw is sleeping"
        ;;
    *)
        echo "Usage: $0 {start|stop|restart|status|wake|sleep}"
        echo ""
        echo "  start   - Start OpenClaw Gateway"
        echo "  stop    - Stop OpenClaw Gateway"
        echo "  restart - Restart OpenClaw Gateway"
        echo "  status  - Show current status"
        echo "  wake    - Wake up OpenClaw (alias for start)"
        echo "  sleep   - Put OpenClaw to sleep (alias for stop)"
        exit 1
        ;;
esac
