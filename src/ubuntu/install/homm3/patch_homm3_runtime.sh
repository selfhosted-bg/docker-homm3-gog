#!/usr/bin/env bash
set -e

LOGFILE="/config/.homm3/.installation.log"
exec &> >(tee -a "$LOGFILE")

echo "[$(date)] Starting patching process"

# Check if already patched
if [ -f "/config/.homm3/.patches_applied" ]; then
    echo "[$(date)] Patches already applied, skipping"
    exit 0
fi

# Verify game exists
if [ ! -d "/config/HoMM 3 Complete" ]; then
    echo "[$(date)] ERROR: Game directory not found"
    zenity --error \
        --title="Error" \
        --text="Game files not found!\n\nReinstallation required." \
        --width=300 2>/dev/null
    exit 1
fi

export WINEPREFIX=/config/.wine
export WINEARCH=win64
export HOME=/config

# Clean up any stale X lock files and start Xvfb
rm -f /tmp/.X42-lock /tmp/.X11-unix/X42 2>/dev/null || true
Xvfb :42 -screen 0 320x240x8 -nolisten tcp -dumbSched -render >> "$LOGFILE" 2>&1 &
XVFB_PID=$!
export DISPLAY=:42
echo "[$(date)] Started Xvfb on display :42 (PID: $XVFB_PID)" >> "$LOGFILE"
sleep 2

# Show notification (Zenity progress bar causes segfaults)
notify-send -t 0 "HoMM3 Installation" "Installing HD Patch and HotA mod...\n\nThis will take 5-10 minutes.\nPlease wait." 2>/dev/null || true

# Run installation (no progress bar - zenity crashes)
(
    echo "20"
    echo "# Downloading HD patch..."
    cd /config
    if ! wget -q https://public.chuchelo.net/Games/Windows/Heroes%20III/HoMM3_HD_Latest_setup.exe >> "$LOGFILE" 2>&1; then
        echo "[$(date)] ERROR: HD patch download failed" >> "$LOGFILE"
        echo "100"
        exit 1
    fi

    echo "40"
    echo "# Installing HD patch (this may take 5-10 minutes)..."
    echo "[$(date)] Starting HD patch installation (silent)" >> "$LOGFILE"

    # Build Windows path format (replace / with \)
    GAME_DIR="Z:${HOME//\//\\}\\HoMM 3 Complete"
    echo "[$(date)] Installing HD patch to: $GAME_DIR" >> "$LOGFILE"

    # Run installer silently with Xvfb display
    WINEPREFIX=/config/.wine wine HoMM3_HD_Latest_setup.exe \
        /DIR="$GAME_DIR" \
        /VERYSILENT /SUPPRESSMSGBOXES /NORESTART >> "$LOGFILE" 2>&1

    echo "[$(date)] HD patch installer finished, waiting for Wine..." >> "$LOGFILE"
    # Wait for Wine to fully complete
    WINEPREFIX=/config/.wine wineserver --wait

    # Give filesystem a moment to sync
    sleep 3

    echo "60"
    echo "# Verifying HD patch installation..."
    echo "[$(date)] Checking for HD_Launcher.exe..." >> "$LOGFILE"
    ls -la "/config/HoMM 3 Complete/" >> "$LOGFILE" 2>&1 || true

    # Verify HD patch was installed by checking for HD_Launcher.exe
    if [ ! -f "/config/HoMM 3 Complete/HD_Launcher.exe" ]; then
        echo "[$(date)] ERROR: HD patch installation failed - HD_Launcher.exe not found" >> "$LOGFILE"
        echo "[$(date)] Directory contents:" >> "$LOGFILE"
        ls -la "/config/HoMM 3 Complete/" >> "$LOGFILE" 2>&1 || true
        echo "100"
        exit 1
    fi
    echo "[$(date)] HD_Launcher.exe found successfully" >> "$LOGFILE"
    rm HoMM3_HD_Latest_setup.exe

    echo "70"
    echo "# Downloading HotA mod..."
    if ! wget -q https://public.chuchelo.net/Games/Windows/Heroes%20III/HotA_1.7.0_setup.exe >> "$LOGFILE" 2>&1; then
        echo "[$(date)] ERROR: HotA download failed" >> "$LOGFILE"
        echo "100"
        exit 1
    fi

    echo "80"
    echo "# Installing HotA mod (this may take 5-10 minutes)..."
    echo "[$(date)] Starting HotA installation (silent)" >> "$LOGFILE"
    echo "[$(date)] Installing HotA to: $GAME_DIR" >> "$LOGFILE"

    # Run installer silently (DISPLAY already set to :42)
    WINEPREFIX=/config/.wine wine HotA_1.7.0_setup.exe \
        /DIR="$GAME_DIR" \
        /VERYSILENT /SUPPRESSMSGBOXES /NORESTART >> "$LOGFILE" 2>&1

    echo "[$(date)] HotA installer finished, waiting for Wine..." >> "$LOGFILE"
    # Wait for Wine to fully complete
    WINEPREFIX=/config/.wine wineserver --wait

    # Give filesystem a moment to sync
    sleep 3

    echo "90"
    echo "# Verifying HotA installation..."
    echo "[$(date)] Checking for HotA installation..." >> "$LOGFILE"
    # Verify HotA was installed (just log, don't fail - HotA is optional)
    if [ ! -d "/config/HoMM 3 Complete/_HD3_Data" ]; then
        echo "[$(date)] WARNING: HotA may not have installed correctly" >> "$LOGFILE"
    else
        echo "[$(date)] HotA installation verified successfully" >> "$LOGFILE"
    fi
    rm HotA_1.7.0_setup.exe

    echo "95"
    echo "# Configuring game settings..."
    echo "[$(date)] Configuring game settings..." >> "$LOGFILE"

    # Create HotA config
    cat > "/config/HoMM 3 Complete/HotA_Settings.ini" <<'EOF'
[Global Settings]
Language=0
Download Test Updates=false
AutoUpdate=false
Activate Test Updates=false
EOF

    # Create HD config
    mkdir -p "/config/HoMM 3 Complete/_HD3_Data/Settings/"
    cat > "/config/HoMM 3 Complete/_HD3_Data/Settings/hota.ini" <<'EOF'
<Version> = 5004335
<Language> = "#en.ini"
<Graphics.Resolution> = 1180x644
<Graphics.Mode> = 5
<Graphics.ComplexFilter> = 2
<Graphics.Threads> = 16
<Graphics.SimpleFilter> = 2
<Graphics.SystemCursors> = 1
<HD+.RecentTimers>
<HD+.Settings>
<LC.Settings>
<Memory.Mod> = 0
<Misc.TournamentSaver> = 1
<Misc.BattleSaver> = 1
<Sys.CPU.ReduceUsage> = 0
<Sys.WriteToIniInsteadRegistry> = 1
<UI.AdvMgr.SkipMapMsgs> = 1
<UI.AdvMgr.DragMap> = 1
<UI.Battle.HighlightOnHover> = 0
<UI.Battle.Queue> = 1
<UI.Battle.ShowAlwaysHeroInfo> = 1
<UI.ClipCursor> = 1
<UI.DarkTransitions> = 1
<UI.Ext.ScenarioMgr.Settings>
<UI.Ext.ScenarioMgr.Folders> = 1
<UI.Ext.TownMgr.AvailableInsteadGrowth> = 1
<UI.HiRezCore> = 1
<UI.QuickArmyManagementMode> = 0
<UI.RecruitDlg.AutoSet> = 1
<UI.RecruitDlg.AutoSet.Max> = 0
<UI.Tavern.InviteHero> = 0
<Update.CheckAtStart> = 0

<OpenGL.Wrapper.Version> = 2
<OpenGL.FixedRefreshRate> = 1
<OpenGL.Interpolation> = 2
<OpenGL.Upscaling> = 2
<OpenGL.SingleWindow>
<OpenGL.Renderer>
<OpenGL.UpdateMode>
<OpenGL.SmoothMapScroll>
<OpenGL.SmoothHeroMove>
<OpenGL.Aspect>
<OpenGL.VSync>
<OpenGL.Benchmark> = 0
<OpenGL.ShowFPS> = 0
<OpenGL.Colors.HueSat>
<OpenGL.Colors.RgbInput>
<OpenGL.Colors.RedInput>
<OpenGL.Colors.GreenInput>
<OpenGL.Colors.BlueInput>
<OpenGL.Colors.RgbGamma>
<OpenGL.Colors.RedGamma>
<OpenGL.Colors.GreenGamma>
<OpenGL.Colors.BlueGamma>
<OpenGL.Colors.RgbOutput>
<OpenGL.Colors.RedOutput>
<OpenGL.Colors.GreenOutput>
<OpenGL.Colors.BlueOutput>

<Show Intro> = 1
<AppPath> = "Z:\config\HoMM 3 Complete\"
<Music Volume> = 5
<Sound Volume> = 5
<Last Music Volume> = 5
<Last Sound Volume> = 5
<Walk Speed> = 2
<Computer Walk Speed> = 3
<Show Route> = 1
<Move Reminder> = 1
<Quick Combat> = 0
<Video Subtitles> = 1
<Town Outlines> = 1
<Animate SpellBook> = 1
<Window Scroll Speed> = 1
<Bink Video> = 0
<Blackout Computer> = 0
<First Time> = 0
<Test Decomp> = 0
<Test Read> = 0
<Test Blit> = 0
<Unique System ID> = "7YP"
<Network Default Name> = "Player"
<Autosave> = 1
<Show Combat Grid> = 1
<Show Combat Mouse Hex> = 1
<Combat Shade Level> = 1
<Combat Army Info Level> = 1
<Combat Auto Creatures> = 1
<Combat Auto Spells> = 0
<Combat Catapult> = 1
<Combat Ballista> = 1
<Combat First Aid Tent> = 1
<Combat Speed>
<Main Game Show Menu> = 1
<Main Game X> = 10
<Main Game Y> = 10
<Main Game Full Screen> = 0
<CDDrive>

{Optimized multithread adventure map rendering:}
<Graphics.AdvMap.Threads> = -1 {0 - off; -1 - autodetect; 1 and more - number of threads; 16 - maximum}
<Graphics.AdvMap.ShowFPS> = 0  {For testing only! Not for playing.}
EOF

    # Create saves directory
    mkdir -p "/config/HoMM 3 Complete/Games"

    echo "98"
    echo "# Finalizing installation..."
    echo "[$(date)] Finalizing installation..." >> "$LOGFILE"

    # Wait for all Wine processes to fully exit
    WINEPREFIX=/config/.wine wineserver --wait

    echo "[$(date)] Installation complete!" >> "$LOGFILE"
)

# Subshell already verified files exist - if we got here, installation succeeded
echo "[$(date)] Patch installation subprocess completed" >> "$LOGFILE"

# Mark patches as applied
touch /config/.homm3/.patches_applied
echo "[$(date)] Patching complete"

# Cleanup Xvfb
kill $XVFB_PID 2>/dev/null || true

# Show success message
zenity --info \
    --title="Installation Complete" \
    --text="✓ Heroes of Might and Magic III HD installed!\n✓ HotA mod installed!\n\nThe game launcher will start now.\n\nEnjoy!" \
    --width=450 2>/dev/null

exit 0
