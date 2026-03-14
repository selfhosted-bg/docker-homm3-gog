#!/usr/bin/env bash
set -ex

# install mono
git clone https://github.com/kuhaleyka/docker-wine.git && \
bash ./docker-wine/download_gecko_and_mono.sh "$(wine --version | sed -E 's/^wine-//')"
