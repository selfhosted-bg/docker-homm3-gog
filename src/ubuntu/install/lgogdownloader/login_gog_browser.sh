#!/usr/bin/env bash
set -e

LOGFILE="/config/.homm3/.installation.log"
AUTH_URL_FILE="/tmp/gog_auth_url.txt"
REDIRECT_URL_FILE="/tmp/gog_redirect_url.txt"

echo "[$(date)] Starting GOG browser login" >> "$LOGFILE"

# Clean up old files
rm -f "$AUTH_URL_FILE" "$REDIRECT_URL_FILE"

# Start expect script in background
expect /opt/startup/login_gog_browser.exp "$AUTH_URL_FILE" "$REDIRECT_URL_FILE" "$LOGFILE" &
EXPECT_PID=$!

# Wait for auth URL file to be created
echo "[$(date)] Waiting for auth URL..." >> "$LOGFILE"
for i in {1..30}; do
    if [ -f "$AUTH_URL_FILE" ]; then
        break
    fi
    sleep 1
done

if [ ! -f "$AUTH_URL_FILE" ]; then
    echo "[$(date)] ERROR: Timeout waiting for auth URL" >> "$LOGFILE"
    kill $EXPECT_PID 2>/dev/null || true
    zenity --error \
        --title="Login Failed" \
        --text="Could not get GOG authentication URL.\n\nCheck /config/.homm3/.installation.log for details." \
        --width=400 2>/dev/null
    exit 1
fi

# Read the auth URL
AUTH_URL=$(cat "$AUTH_URL_FILE")
echo "[$(date)] Got auth URL: $AUTH_URL" >> "$LOGFILE"

# Show instructions to user
zenity --info \
    --title="GOG Login Required" \
    --text="Firefox will open with the GOG login page.\n\n1. Login to your GOG account\n2. After successful login, the page will show \"Login successful\"\n3. Copy the FULL URL from the browser address bar\n4. Paste it in the next dialog\n\nClick OK to open Firefox..." \
    --width=550 2>/dev/null

# Open Firefox with the auth URL
firefox "$AUTH_URL" >> "$LOGFILE" 2>&1 &
FIREFOX_PID=$!

# Get redirect URL from user
REDIRECT_URL=$(zenity --entry \
    --title="GOG Login - Paste URL" \
    --text="After logging in to GOG, paste the FULL URL from your browser here:\n\n(It should start with: https://embed.gog.com/on_login_success...)" \
    --width=600 2>/dev/null)

if [ -z "$REDIRECT_URL" ]; then
    echo "[$(date)] ERROR: No redirect URL provided" >> "$LOGFILE"
    kill $EXPECT_PID 2>/dev/null || true
    kill $FIREFOX_PID 2>/dev/null || true
    rm -f "$AUTH_URL_FILE" "$REDIRECT_URL_FILE"
    zenity --error \
        --title="Login Cancelled" \
        --text="No URL provided.\n\nLogin cancelled." \
        --width=400 2>/dev/null
    exit 1
fi

echo "[$(date)] User provided redirect URL" >> "$LOGFILE"

# Write redirect URL to file for expect script
echo "$REDIRECT_URL" > "$REDIRECT_URL_FILE"

# Wait for expect script to complete
wait $EXPECT_PID
EXPECT_EXIT=$?

# Cleanup
kill $FIREFOX_PID 2>/dev/null || true
rm -f "$AUTH_URL_FILE" "$REDIRECT_URL_FILE"

if [ $EXPECT_EXIT -eq 0 ]; then
    echo "[$(date)] GOG login successful" >> "$LOGFILE"
    zenity --info \
        --title="Login Successful" \
        --text="✓ Successfully logged in to GOG!\n\nGame download will now begin." \
        --timeout=3 \
        --width=400 2>/dev/null
    exit 0
else
    echo "[$(date)] ERROR: GOG login failed" >> "$LOGFILE"
    zenity --error \
        --title="Login Failed" \
        --text="GOG login failed.\n\nPlease check the URL you pasted.\nCheck /config/.homm3/.installation.log for details." \
        --width=400 2>/dev/null
    exit 1
fi
