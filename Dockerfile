FROM ghcr.io/linuxserver/baseimage-selkies:ubuntunoble

ARG BUILD_DATE="$(date +'%Y%m%d-%H%M%S')"
ARG VERSION="0.2-runtime"
LABEL build_version="Selfhoste.bg version:- ${VERSION} Build-date:- ${BUILD_DATE}"
LABEL maintainer="selfhosted-bg"

### title
ENV TITLE="HoMM3" \
    NO_GAMEPAD=true

### Environment config
ENV HOME=/opt/games \
    STARTUPDIR=/opt/startup \
    DEBIAN_FRONTEND=noninteractive
ENV INST_SCRIPTS=$STARTUPDIR/install

RUN mkdir -p $HOME && chown 1000:0 $HOME
WORKDIR $HOME

### Install WINE
COPY ./src/ubuntu/install/wine $INST_SCRIPTS/wine/
RUN bash $INST_SCRIPTS/wine/install_wine.sh && rm -rf $INST_SCRIPTS/wine/

### Install Mono for Wine (needed for HD patch installers)
RUN git clone https://github.com/kuhaleyka/docker-wine.git && \
    bash docker-wine/download_gecko_and_mono.sh "$(wine --version | sed -E 's/^wine-//')" && \
    rm -rf docker-wine

### Install Firefox from Mozilla PPA (needed for lgogdownloader browser login)
RUN apt-get install -y --no-install-recommends software-properties-common && \
    add-apt-repository -y ppa:mozillateam/ppa && \
    echo 'Package: *\nPin: release o=LP-PPA-mozillateam\nPin-Priority: 1001' > /etc/apt/preferences.d/mozilla-firefox && \
    apt-get update && \
    apt-get install -y --no-install-recommends firefox && \
    apt-get remove -y software-properties-common

### Build lgogdownloader from source (for --browser-login support) 
RUN apt-get install -y --no-install-recommends \
    build-essential \
    cmake \
    pkg-config \
    libboost-filesystem-dev \
    libboost-program-options-dev \
    libboost-regex-dev \
    libboost-system-dev \
    libboost-iostreams-dev \
    libboost-date-time-dev \
    libcurl4-openssl-dev \
    libjsoncpp-dev \
    libtinyxml2-dev \
    librhash-dev \
    libtidy-dev \
    zlib1g-dev \
    git

RUN cd /tmp && \
    git clone https://github.com/Sude-/lgogdownloader.git && \
    cd lgogdownloader && \
    cmake . -DCMAKE_INSTALL_PREFIX=/usr -DCMAKE_BUILD_TYPE=Release && \
    make -j$(nproc) && \
    make install && \
    cd / && \
    rm -rf /tmp/lgogdownloader

### Clean up build dependencies (useing autoremove would breaking base image)
RUN apt-get remove -y \
    build-essential \
    cmake \
    git \
    libboost-filesystem-dev \
    libboost-program-options-dev \
    libboost-regex-dev \
    libboost-system-dev \
    libboost-iostreams-dev \
    libboost-date-time-dev \
    libjsoncpp-dev \
    libtinyxml2-dev \
    librhash-dev \
    libtidy-dev \
    zlib1g-dev

### Install other utilities
RUN apt-get install -y --no-install-recommends xvfb wget zenity feh expect

### Create Wine template prefix
USER 1000
RUN mkdir -p /opt/games/.wine_template && \
    WINEPREFIX=/opt/games/.wine_template WINEARCH=win64 wineboot --init && \
    cat << 'EOF' > /tmp/disable_x11.reg
Windows Registry Editor Version 5.00

[HKEY_USERS\S-1-5-21-0-0-0-1000\Software\Wine\X11 Driver]
"Managed"="N"

EOF

RUN WINEPREFIX=/opt/games/.wine_template wine regedit /tmp/disable_x11.reg && rm /tmp/disable_x11.reg

USER root

### Copy runtime installation scripts
COPY ./src/ubuntu/install/lgogdownloader/login_gog_browser.exp $STARTUPDIR/
COPY ./src/ubuntu/install/lgogdownloader/login_gog_browser.sh $STARTUPDIR/
COPY ./src/ubuntu/install/homm3/install_homm3_runtime.sh $STARTUPDIR/
COPY ./src/ubuntu/install/homm3/patch_homm3_runtime.sh $STARTUPDIR/
RUN chmod +x $STARTUPDIR/*.sh $STARTUPDIR/*.exp

### Copy local config files
COPY /root /

### Set HoMM3 background
RUN mkdir -p /usr/share/backgrounds
COPY img/bg_heroes3.png /usr/share/backgrounds/bg_default.png

### Clean up
RUN echo "**** cleanup ****" && \
  apt-get autoclean && \
  rm -rf \
    /opt/games/.cache \
    /opt/games/.launchpadlib \
    /var/lib/apt/lists/* \
    /var/tmp/* \
    /tmp/*

### Reset HOME to /config for runtime
ENV HOME=/config

EXPOSE 3000 3001 8082
VOLUME /config
