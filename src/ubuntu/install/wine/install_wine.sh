#!/bin/bash

# This script currently supports Ubuntu only
dpkg --add-architecture i386
mkdir -p /usr/share/keyrings
curl -fsSL https://dl.winehq.org/wine-builds/winehq.key | gpg --dearmor -o /usr/share/keyrings/winehq-archive-keyring.gpg
echo "deb [signed-by=/usr/share/keyrings/winehq-archive-keyring.gpg] http://dl.winehq.org/wine-builds/ubuntu/ $(lsb_release -cs) main" > /etc/apt/sources.list.d/winehq.list
apt-get update
apt-get install -y software-properties-common
apt-get install -y --install-recommends winehq-stable winetricks
