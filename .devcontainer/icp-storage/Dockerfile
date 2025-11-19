FROM mcr.microsoft.com/devcontainers/base:ubuntu-24.04

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        ca-certificates \
        curl \
        unzip \
        fonts-noto-cjk \
        fonts-noto-cjk-extra \
        fontconfig \
    && fc-cache -fv \
    && rm -rf /var/lib/apt/lists/*

COPY .devcontainer/icp-storage/setup.sh /tmp/setup.sh
RUN chmod +x /tmp/setup.sh
