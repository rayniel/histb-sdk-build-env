FROM docker.io/library/ubuntu:14.04

ENV DEBIAN_FRONTEND=noninteractive \
    HOME=/tmp \
    SHELL=/bin/bash

RUN printf '%s\n' \
    'deb http://archive.ubuntu.com/ubuntu trusty main restricted universe multiverse' \
    'deb http://archive.ubuntu.com/ubuntu trusty-updates main restricted universe multiverse' \
    'deb http://security.ubuntu.com/ubuntu trusty-security main restricted universe multiverse' \
    > /etc/apt/sources.list \
    && apt-get -o Acquire::Check-Valid-Until=false update \
    && apt-get install -y --no-install-recommends \
        autoconf \
        automake \
        bc \
        bison \
        build-essential \
        ca-certificates \
        cpio \
        dos2unix \
        flex \
        gawk \
        gettext \
        git \
        libncurses5-dev \
        libtool \
        lsb-release \
        make=3.81-8.2ubuntu3 \
        patch \
        perl \
        pkg-config \
        python \
        rsync \
        unzip \
        xz-utils \
        zip \
        zlib1g-dev \
    && rm -rf /var/lib/apt/lists/* \
    && ln -sf /bin/bash /bin/sh

WORKDIR /sdk

COPY entrypoint.sh /usr/local/bin/histb-entrypoint

ENTRYPOINT ["/usr/local/bin/histb-entrypoint"]
CMD []
