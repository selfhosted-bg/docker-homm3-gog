#!/usr/bin/env bash
set -ex

# Configure Wine
WINEPREFIX=${HOME}/.wine WINEARCH=win64 wineboot --init
cat << EOF > ${HOME}/disable_x11_managed_window.reg
Windows Registry Editor Version 5.00

[HKEY_USERS\S-1-5-21-0-0-0-1000\Software\Wine\X11 Driver]
"Managed"="N"

EOF
WINEPREFIX=${HOME}/.wine WINEARCH=win64 wine regedit ${HOME}/disable_x11_managed_window.reg && rm ${HOME}/disable_x11_managed_window.reg

Xvfb :42 -screen 0 320x240x8 -nolisten tcp -dumbSched -render &
export DISPLAY=:42

# Install HD patch
wget -q https://public.chuchelo.net/Games/Windows/Heroes%20III/HoMM3_HD_Latest_setup.exe
WINEPREFIX=${HOME}/.wine wine HoMM3_HD_Latest_setup.exe /DIR="Z:${HOME//\//\\}\HoMM 3 Complete" /verysilent /suppressmsgboxes && \
rm HoMM3_HD_Latest_setup.exe

# Install HotA mode
wget -q https://public.chuchelo.net/Games/Windows/Heroes%20III/HotA_1.7.0_setup.exe
WINEPREFIX=${HOME}/.wine wine HotA_1.7.0_setup.exe /DIR="Z:${HOME//\//\\}\HoMM 3 Complete" /verysilent /suppressmsgboxes && \
rm HotA_1.7.0_setup.exe

# Configure HotA
cat << EOF > ${HOME}/HoMM\ 3\ Complete/HotA_Settings.ini
[Global Settings]
Language=0
Download Test Updates=false
AutoUpdate=false
Activate Test Updates=false
EOF

mkdir -p ${HOME}/HoMM\ 3\ Complete/_HD3_Data/Settings/
cat << EOF > ${HOME}/HoMM\ 3\ Complete/_HD3_Data/Settings/hota.ini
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
<AppPath> = "Z:\opt\games\HoMM 3 Complete\"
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

# remove HotA HD executable as it needs regenration, couln't find a way to generate it autmatically
rm ${HOME}/HoMM\ 3\ Complete/h3hota\ HD.exe

# Move some links created during installation to real home
#cp -r ${HOME}/.local /home/kasm-default-profile/ && rm -rf ${HOME}/.local
#cp -r ${HOME}/.config /home/kasm-default-profile/ && rm -rf ${HOME}/.config
# install -m 755 /home/kasm-default-profile/.local/share/applications/wine/Programs/HoMM3\ HD/HoMM3\ HD.desktop /home/kasm-default-profile/Desktop/HoMM3_HD.desktop

# Saved games direcotry will be copied to persistent volume or home before custom_startup.sh exits ... for now
mkdir -p ${HOME}/HoMM\ 3\ Complete/Games

# Create VirtualGL wrapper script
cat >${HOME}/heroes3hd_launcher <<EOL
#!/usr/bin/env bash
cd /opt/games/HoMM\ 3\ Complete/
export WINEPREFIX=/opt/games/.wine
# there seems to be some race condition when starting for the first time
# trying to display text message first to avoid that
wineserver -k
if [ ! -f /tmp/msg-sent-tag ] ; then
    zenity --info --ellipsize --text="After launcher starts. Please choice game type and clock on 'Create HD.exe', then Play button."
    touch /tmp/msg-sent-tag
fi
notify-send -t 10000 'Loading Heroes 3 HD Launcher ...'
if [ -f /opt/VirtualGL/bin/vglrun ] && [ ! -z "\${KASM_EGL_CARD}" ] && [ ! -z "\${KASM_RENDERD}" ] && [ -O "\${KASM_RENDERD}" ] && [ -O "\${KASM_EGL_CARD}" ] ; then
    echo "Starting Heroes 3 with GPU Acceleration on EGL device \${KASM_EGL_CARD}"
    vglrun -d "\${KASM_EGL_CARD}" wine HD_Launcher.exe "\$@"
else
    echo "Starting Heroes 3"
    wine HD_Launcher.exe "\$@"
fi
notify-send -t 5000 'Launcher will reload, standby!'
wineserver --wait
EOL
chmod +x ${HOME}/heroes3hd_launcher