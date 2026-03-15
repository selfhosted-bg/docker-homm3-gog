FROM ghcr.io/linuxserver/baseimage-selkies:ubuntunoble AS basebuild

# set version label
ARG BUILD_DATE="$(date +'%Y%m%d-%H%M%S')"
ARG VERSION="0.1"
LABEL build_version="Selfhoste.bg version:- ${VERSION} Build-date:- ${BUILD_DATE}"
LABEL maintainer="selfhosted-bg"

# title
ENV TITLE="HoMM3" \
    NO_GAMEPAD=true

### Envrionment config
ENV HOME=/opt/games \
    STARTUPDIR=/opt/startup \
    DEBIAN_FRONTEND=noninteractive
ENV INST_SCRIPTS=$STARTUPDIR/install

RUN mkdir -p $HOME && chown 1000:0 $HOME
WORKDIR $HOME

### Install WINE and Xvfb
COPY ./src/ubuntu/install/wine $INST_SCRIPTS/wine/
RUN bash $INST_SCRIPTS/wine/install_wine.sh  && rm -rf $INST_SCRIPTS/wine/
RUN git clone https://github.com/kuhaleyka/docker-wine.git && \
    bash docker-wine/download_gecko_and_mono.sh "$(wine --version | sed -E 's/^wine-//')" && \
    rm -rf docker-wine
RUN apt-get install -y --no-install-recommends xvfb wget zenity feh

### Install lgogdownloader
ARG USE_GOGDOWNLOADER="true"
RUN if [ "$USE_GOGDOWNLOADER" = "true" ]; then \
        apt-get update && \
        apt-get install -y --no-install-recommends \
            lgogdownloader \
            expect; \
    else \
        echo "Skipping GOGDownloader installation"; \
    fi

### Install HoMM3
ARG GOG_USERNAME
ARG HOMM3_TARBAL_URL
ARG HOMM_VERSION="heroes_of_might_and_magic_3_complete_edition"
COPY ./src/ubuntu/install/lgogdownloader/login_gog_com.exp $STARTUPDIR/login_gog_com.exp
USER 1000
RUN --mount=type=secret,id=gog_password,uid=1000,env=GOG_PASSWORD if [ "$USE_GOGDOWNLOADER" = "true" ]; then \
        expect $STARTUPDIR/login_gog_com.exp "$GOG_USERNAME" "$GOG_PASSWORD" && \
        lgogdownloader --galaxy-install $HOMM_VERSION && \
        rm -rf $HOME/{.config,.cache}/lgogdownloader; \
    else \
        wget -q -O heroes_of_might_and_magic_3_complete_edition.tar.gz "$HOMM3_TARBAL_URL" && \
        tar zxf heroes_of_might_and_magic_3_complete_edition.tar.gz && \
        rm heroes_of_might_and_magic_3_complete_edition.tar.gz; \
    fi

### Stage 2: patching
### Patch and create desktop file
FROM basebuild AS patchbase

## install mono and gecko
USER root

COPY ./src/ubuntu/install/homm3/install_mono.sh $INST_SCRIPTS/mono/
RUN bash $INST_SCRIPTS/mono/install_mono.sh && rm -rf $INST_SCRIPTS/mono

USER 1000

### Patch HoMM3
COPY ./src/ubuntu/install/homm3/patch_homm3.sh $HOME/patch_homm3.sh
RUN bash $HOME/patch_homm3.sh && rm -rf $HOME/patch_homm3.sh

# Move buildtime dockremap Windows user data to runtime abc
RUN mv $HOME/.wine/drive_c/users/dockremap $HOME/.wine/drive_c/users/abc

USER root

# Move the launcher to /usr/bin
RUN mv $HOME/heroes3hd_launcher /usr/bin/ && chmod +x /usr/bin/heroes3hd_launcher

# Set HoMM3 background
RUN mkdir -p /usr/share/backgrounds
COPY img/bg_heroes3.png /usr/share/backgrounds/bg_default.png

# Copy local config files (autostart, menu.xml, etc.)
COPY /root /

RUN echo "**** cleanup ****" && \
  apt-get autoclean && \
  rm -rf \
    /opt/games/.cache \
    /opt/games/.launchpadlib \
    /var/lib/apt/lists/* \
    /var/tmp/* \
    /tmp/*

# ports and volumes
EXPOSE 3000 3001 8082
VOLUME /config
