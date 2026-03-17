#!/usr/bin/env bash
set -e

LOGFILE="/config/.homm3/.installation.log"
mkdir -p /config/.homm3
exec &> >(tee -a "$LOGFILE")

echo "[$(date)] Starting HoMM3 runtime installation"

# Show initial notification
notify-send -t 0 "HoMM3 Installation" "Initializing game installation...\nPlease wait, this may take a minute." 2>/dev/null || true

# Initialize Wine prefix if not exists
if [ ! -d "/config/.wine" ]; then
    # Show progress during Wine initialization
    zenity --info \
        --title="First Run - Initializing" \
        --text="Setting up Wine environment...\n\nThis only happens on first run and may take 30-60 seconds.\n\nPlease wait..." \
        --timeout=2 \
        --width=450 2>/dev/null &
    echo "[$(date)] Copying Wine prefix template"
    cp -r /opt/games/.wine_template /config/.wine

    # Rename user directory from dockremap to runtime user
    RUNTIME_USER=$(whoami)
    if [ -d "/config/.wine/drive_c/users/dockremap" ]; then
        echo "[$(date)] Renaming Wine user from dockremap to $RUNTIME_USER"
        mv "/config/.wine/drive_c/users/dockremap" "/config/.wine/drive_c/users/$RUNTIME_USER"
    fi

    # Update Wine prefix to set up Program Files paths and refresh registry
    echo "[$(date)] Updating Wine prefix registry..."
    export WINEPREFIX=/config/.wine
    export WINEARCH=win64
    DISPLAY=:0 wineboot --update >> "$LOGFILE" 2>&1

    # Add Program Files registry entries if missing
    cat > /tmp/program_files.reg << 'EOF'
Windows Registry Editor Version 5.00

[HKEY_LOCAL_MACHINE\Software\Microsoft\Windows\CurrentVersion]
"ProgramFilesDir"="C:\\Program Files"
"ProgramFilesDir (x86)"="C:\\Program Files (x86)"
"ProgramW6432Dir"="C:\\Program Files"
"CommonFilesDir"="C:\\Program Files\\Common Files"
"CommonFilesDir (x86)"="C:\\Program Files (x86)\\Common Files"
"CommonW6432Dir"="C:\\Program Files\\Common Files"

EOF
    WINEPREFIX=/config/.wine wine regedit /tmp/program_files.reg >> "$LOGFILE" 2>&1
    rm /tmp/program_files.reg
    echo "[$(date)] Wine prefix initialized successfully"

    # Notify completion
    notify-send -t 3000 "HoMM3 Installation" "Wine environment ready! ✓" 2>/dev/null || true
fi

export WINEPREFIX=/config/.wine
export WINEARCH=win64
export HOME=/config

# Check if game is already installed
if [ -f "/config/.homm3/.game_installed" ]; then
    echo "[$(date)] Game already installed, proceeding to patching"
    /opt/startup/patch_homm3_runtime.sh
    exit $?
fi

# Show installation method selection
INSTALL_METHOD=$(zenity --list \
    --title="HoMM3 Installation" \
    --text="Welcome to Heroes of Might and Magic III!\n\nPlease choose an installation method:" \
    --radiolist \
    --column="" --column="Method" --column="Description" \
    TRUE "gog" "Download from GOG.com (requires account)" \
    FALSE "tarball" "Use pre-downloaded game archive (URL or local file)" \
    FALSE "cancel" "Exit without installing" \
    --height=400 --width=650 2>/dev/null)

if [ "$INSTALL_METHOD" = "cancel" ] || [ -z "$INSTALL_METHOD" ]; then
    zenity --info --title="Installation Cancelled" --text="Installation cancelled.\n\nYou can restart the container to try again." --width=400 2>/dev/null
    exit 1
fi

echo "$INSTALL_METHOD" > /config/.homm3/install_method.txt
echo "[$(date)] Installation method selected: $INSTALL_METHOD"

# GOG Installation Function
install_from_gog() {
    echo "[$(date)] Starting GOG installation"

    # Try credential-based login first (faster), fall back to browser if needed
    CREDENTIALS=$(zenity --forms \
        --title="GOG Login" \
        --text="Enter your GOG.com credentials:\n\n(Or click Cancel to use browser login instead)" \
        --add-entry="Email" \
        --add-password="Password" \
        --separator="|" \
        --width=450 2>/dev/null)

    LOGIN_SUCCESS=false

    if [ -n "$CREDENTIALS" ]; then
        GOG_EMAIL=$(echo "$CREDENTIALS" | cut -d'|' -f1)
        GOG_PASSWORD=$(echo "$CREDENTIALS" | cut -d'|' -f2)

        if [ -n "$GOG_EMAIL" ] && [ -n "$GOG_PASSWORD" ]; then
            echo "[$(date)] Attempting credential-based login..." >> "$LOGFILE"

            # Try expect-based login
            if expect /opt/startup/login_gog_com.exp "$GOG_EMAIL" "$GOG_PASSWORD" >> "$LOGFILE" 2>&1; then
                echo "[$(date)] Credential login successful!" >> "$LOGFILE"
                LOGIN_SUCCESS=true
            else
                echo "[$(date)] Credential login failed (may require 2FA or browser login)" >> "$LOGFILE"
                zenity --info \
                    --title="Login Method Changed" \
                    --text="Username/password login failed.\n\nThis may be due to:\n• Two-factor authentication enabled\n• New GOG security requirements\n\nSwitching to browser-based login..." \
                    --timeout=5 \
                    --width=450 2>/dev/null
            fi
        fi
    fi

    # If credential login didn't work, try browser login
    if [ "$LOGIN_SUCCESS" = false ]; then
        echo "[$(date)] Using browser-based login" >> "$LOGFILE"
        if ! /opt/startup/login_gog_browser.sh; then
            echo "[$(date)] ERROR: GOG login failed" >> "$LOGFILE"
            exit 1
        fi
    fi

    # Show progress dialog for download
    (
        echo "30"
        echo "# Downloading Heroes of Might and Magic III Complete Edition..."
        echo "# This may take 10-20 minutes depending on your connection"

        # Download game
        cd /config
        if ! lgogdownloader --galaxy-install heroes_of_might_and_magic_3_complete_edition >> "$LOGFILE" 2>&1; then
            echo "[$(date)] ERROR: Game download failed"
            echo "100"
            exit 1
        fi

        echo "90"
        echo "# Cleaning up..."
        rm -rf /config/.config/lgogdownloader /config/.cache/lgogdownloader

        echo "100"
        echo "# Download complete!"
        sleep 1
    ) | zenity --progress \
        --title="Downloading from GOG" \
        --text="Initializing..." \
        --percentage=0 \
        --auto-close \
        --width=500 2>/dev/null

    if [ ${PIPESTATUS[0]} -ne 0 ]; then
        zenity --error --title="Download Failed" --text="GOG download failed!\n\nPlease check:\n• You own HoMM3 on GOG\n• Your internet connection\n\nCheck /config/.homm3/.installation.log for details." --width=400 2>/dev/null
        exit 1
    fi

    echo "[$(date)] GOG installation complete"
}

# Tarball Installation Function
install_from_tarball() {
    echo "[$(date)] Starting tarball installation"

    # Ask for source type
    SOURCE_TYPE=$(zenity --list \
        --title="Tarball Source" \
        --text="How would you like to provide the game archive?" \
        --radiolist \
        --column="" --column="Source" --column="Description" \
        TRUE "url" "Download from a URL" \
        FALSE "local" "Select a local file" \
        --height=300 --width=550 2>/dev/null)

    if [ -z "$SOURCE_TYPE" ]; then
        zenity --error --title="Error" --text="No source type selected!\n\nInstallation cancelled." --width=300 2>/dev/null
        exit 1
    fi

    if [ "$SOURCE_TYPE" = "url" ]; then
        TARBALL_URL=$(zenity --entry \
            --title="Tarball URL" \
            --text="Enter the full URL to the game archive:\n(heroes_of_might_and_magic_3_complete_edition.tar.gz)" \
            --width=600 2>/dev/null)

        if [ -z "$TARBALL_URL" ]; then
            zenity --error --title="Error" --text="URL is required!\n\nInstallation cancelled." --width=300 2>/dev/null
            exit 1
        fi

        (
            echo "10"
            echo "# Downloading game archive..."
            echo "# This may take 10-20 minutes depending on file size and connection"
            cd /config

            # Download with wget
            if ! wget -O heroes_of_might_and_magic_3_complete_edition.tar.gz "$TARBALL_URL" >> "$LOGFILE" 2>&1; then
                echo "[$(date)] ERROR: Download failed"
                echo "100"
                exit 1
            fi

            echo "60"
            echo "# Extracting game files..."

            if ! tar zxf heroes_of_might_and_magic_3_complete_edition.tar.gz >> "$LOGFILE" 2>&1; then
                echo "[$(date)] ERROR: Extraction failed"
                echo "100"
                exit 1
            fi

            echo "90"
            echo "# Cleaning up..."
            rm heroes_of_might_and_magic_3_complete_edition.tar.gz

            echo "100"
            echo "# Extraction complete!"
            sleep 1
        ) | zenity --progress \
            --title="Downloading & Extracting" \
            --text="Initializing..." \
            --percentage=0 \
            --auto-close \
            --width=500 2>/dev/null

        if [ ${PIPESTATUS[0]} -ne 0 ]; then
            zenity --error --title="Installation Failed" --text="Download or extraction failed!\n\nPlease check:\n• The URL is correct and accessible\n• The file is a valid tar.gz archive\n\nCheck /config/.homm3/.installation.log for details." --width=400 2>/dev/null
            exit 1
        fi

    elif [ "$SOURCE_TYPE" = "local" ]; then
        TARBALL_PATH=$(zenity --file-selection \
            --title="Select Game Archive" \
            --file-filter="Tarball files (tar.gz) | *.tar.gz *.tgz" \
            --filename="/config/" 2>/dev/null)

        if [ -z "$TARBALL_PATH" ] || [ ! -f "$TARBALL_PATH" ]; then
            zenity --error --title="Error" --text="Invalid file selection!\n\nInstallation cancelled." --width=300 2>/dev/null
            exit 1
        fi

        (
            echo "30"
            echo "# Extracting game files from archive..."
            cd /config

            if ! tar zxf "$TARBALL_PATH" >> "$LOGFILE" 2>&1; then
                echo "[$(date)] ERROR: Extraction failed"
                echo "100"
                exit 1
            fi

            echo "100"
            echo "# Extraction complete!"
            sleep 1
        ) | zenity --progress \
            --title="Extracting Game Files" \
            --text="Extracting..." \
            --percentage=0 \
            --pulsate \
            --auto-close \
            --width=500 2>/dev/null

        if [ ${PIPESTATUS[0]} -ne 0 ]; then
            zenity --error --title="Extraction Failed" --text="Failed to extract game archive!\n\nPlease verify:\n• The file is a valid tar.gz archive\n• The archive contains HoMM3 game files\n\nCheck /config/.homm3/.installation.log for details." --width=400 2>/dev/null
            exit 1
        fi
    else
        echo "[$(date)] ERROR: Invalid source type"
        exit 1
    fi

    echo "[$(date)] Tarball installation complete"
}

# Check available disk space before installation
REQUIRED_MB=8000
AVAILABLE_MB=$(df -m /config | tail -1 | awk '{print $4}')

if [ "$AVAILABLE_MB" -lt "$REQUIRED_MB" ]; then
    echo "[$(date)] ERROR: Insufficient disk space"
    zenity --error \
        --title="Insufficient Disk Space" \
        --text="Not enough space available!\n\nRequired: ${REQUIRED_MB} MB\nAvailable: ${AVAILABLE_MB} MB\n\nPlease free up space and try again." \
        --width=400 2>/dev/null
    exit 1
fi

# Execute installation method
if [ "$INSTALL_METHOD" = "gog" ]; then
    install_from_gog
elif [ "$INSTALL_METHOD" = "tarball" ]; then
    install_from_tarball
else
    echo "[$(date)] ERROR: Unknown installation method: $INSTALL_METHOD"
    exit 1
fi

# Verify game directory exists
if [ ! -d "/config/HoMM 3 Complete" ]; then
    echo "[$(date)] ERROR: Game directory not found after installation"
    zenity --error \
        --title="Installation Failed" \
        --text="Game directory not found!\n\nThe installation may have failed.\nCheck /config/.homm3/.installation.log for details." \
        --width=400 2>/dev/null
    exit 1
fi

# Mark game as installed
touch /config/.homm3/.game_installed
echo "[$(date)] Game installation complete"

# Proceed to patching
/opt/startup/patch_homm3_runtime.sh
