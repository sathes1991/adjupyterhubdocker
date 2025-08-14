#!/bin/bash

# Script to monitor JupyterHub user activities
# Usage: ./monitor-user-activity.sh [username] [options]

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LOG_DIR="/var/log/jupyterhub-users"

show_help() {
    echo "JupyterHub User Activity Monitor"
    echo ""
    echo "Usage: $0 [OPTIONS] [USERNAME]"
    echo ""
    echo "OPTIONS:"
    echo "  -l, --list           List all users with activity logs"
    echo "  -t, --tail           Follow log in real-time (tail -f)"
    echo "  -n, --lines N        Show last N lines (default: 50)"
    echo "  -a, --all            Show logs for all users"
    echo "  -h, --help           Show this help message"
    echo ""
    echo "EXAMPLES:"
    echo "  $0 nathan                    # Show last 50 lines for user 'nathan'"
    echo "  $0 -t nathan                 # Follow nathan's activity in real-time"
    echo "  $0 -n 100 nathan             # Show last 100 lines for nathan"
    echo "  $0 -a                        # Show logs for all users"
    echo "  $0 -l                        # List all users with logs"
}

list_users() {
    echo "Users with activity logs:"
    echo "========================"
    if docker exec jupyterhub ls "$LOG_DIR" 2>/dev/null | grep '\.log$' | sed 's/\.log$//' | sort; then
        echo ""
        echo "Use: $0 <username> to view their activity"
    else
        echo "No user logs found or container not running."
    fi
}

show_user_log() {
    local username="$1"
    local lines="$2"
    local follow="$3"
    
    if [ -z "$username" ]; then
        echo "Error: Username required"
        show_help
        exit 1
    fi
    
    echo "Activity log for user: $username"
    echo "================================"
    
    if [ "$follow" = "true" ]; then
        echo "Following log in real-time (Ctrl+C to stop)..."
        docker exec jupyterhub tail -f "$LOG_DIR/$username.log" 2>/dev/null || {
            echo "Error: Could not access log for user '$username'"
            echo "Make sure the user exists and the container is running."
            exit 1
        }
    else
        docker exec jupyterhub tail -n "$lines" "$LOG_DIR/$username.log" 2>/dev/null || {
            echo "Error: Could not access log for user '$username'"
            echo "Make sure the user exists and the container is running."
            exit 1
        }
    fi
}

show_all_logs() {
    local lines="$1"
    
    echo "Activity logs for all users:"
    echo "============================"
    
    # Get list of users and show their logs
    users=$(docker exec jupyterhub ls "$LOG_DIR" 2>/dev/null | grep '\.log$' | sed 's/\.log$//')
    
    if [ -z "$users" ]; then
        echo "No user logs found."
        return
    fi
    
    for user in $users; do
        echo ""
        echo "--- User: $user ---"
        docker exec jupyterhub tail -n "$lines" "$LOG_DIR/$user.log" 2>/dev/null || echo "Could not read log for $user"
    done
}

# Default values
USERNAME=""
LINES=50
FOLLOW=false
SHOW_ALL=false
LIST_USERS=false

# Parse command line arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        -h|--help)
            show_help
            exit 0
            ;;
        -l|--list)
            LIST_USERS=true
            shift
            ;;
        -t|--tail)
            FOLLOW=true
            shift
            ;;
        -n|--lines)
            if [[ -n $2 && $2 =~ ^[0-9]+$ ]]; then
                LINES="$2"
                shift 2
            else
                echo "Error: --lines requires a number"
                exit 1
            fi
            ;;
        -a|--all)
            SHOW_ALL=true
            shift
            ;;
        -*)
            echo "Unknown option: $1"
            show_help
            exit 1
            ;;
        *)
            USERNAME="$1"
            shift
            ;;
    esac
done

# Execute based on options
if [ "$LIST_USERS" = "true" ]; then
    list_users
elif [ "$SHOW_ALL" = "true" ]; then
    show_all_logs "$LINES"
elif [ -n "$USERNAME" ]; then
    show_user_log "$USERNAME" "$LINES" "$FOLLOW"
else
    echo "Error: Please specify a username or use --list to see available users"
    echo ""
    show_help
    exit 1
fi