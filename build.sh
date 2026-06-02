#!/bin/bash
# build.sh - Run this on Shanghai server to build the custom APK
# Usage: ./build.sh [--push]

set -euo pipefail

GITHUB_TOKEN="${GITHUB_TOKEN:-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}"
REPO_URL="https://lin1feng:${GITHUB_TOKEN}@github.com/lin1feng/sing-box-for-android.git"
BRANCH="custom-config"
DOCKER_TAG="sing-box-custom:latest"
OUTPUT_DIR="$HOME/sing-box-output"

echo "=== Building custom sing-box APK ==="

# Step 1: Push custom config branch
if [[ "${1:-}" == "--push" ]]; then
    echo "Pushing custom branch..."
    cd /tmp/sfa-custom
    git remote set-url origin "${REPO_URL}"
    git push -f origin custom-config 2>&1
    echo "Branch pushed."
fi

# Step 2: Build Docker image
echo "Building Docker image (this takes 20-40 min)..."
sudo docker build \
    --build-arg GITHUB_TOKEN="${GITHUB_TOKEN}" \
    -t "${DOCKER_TAG}" \
    -f- . 2>&1 << 'DOCKERFILE'
FROM ubuntu:24.04 AS builder

ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update && apt-get install -y --no-install-recommends \
    openjdk-17-jdk wget curl unzip git ca-certificates xz-utils \
    && apt-get clean && rm -rf /var/lib/apt/lists/*

ENV GO_VERSION=1.23.4
RUN wget -q https://go.dev/dl/go${GO_VERSION}.linux-amd64.tar.gz -O /tmp/go.tar.gz \
    && tar -C /usr/local -xzf /tmp/go.tar.gz && rm /tmp/go.tar.gz
ENV PATH=/usr/local/go/bin:${PATH} GOPATH=/go

ENV ANDROID_SDK_ROOT=/opt/android-sdk
ENV CMDLINE_TOOLS_VERSION=11076708
RUN mkdir -p ${ANDROID_SDK_ROOT}/cmdline-tools \
    && wget -q https://dl.google.com/android/repository/commandlinetools-linux-${CMDLINE_TOOLS_VERSION}_latest.zip -O /tmp/cmdline-tools.zip \
    && unzip -q /tmp/cmdline-tools.zip -d /tmp/cmdline-tools \
    && mv /tmp/cmdline-tools/cmdline-tools ${ANDROID_SDK_ROOT}/cmdline-tools/latest \
    && rm /tmp/cmdline-tools.zip
ENV PATH=${ANDROID_SDK_ROOT}/cmdline-tools/latest/bin:${PATH}

RUN yes | sdkmanager --licenses > /dev/null 2>&1 \
    && sdkmanager "platforms;android-35" \
    && sdkmanager "build-tools;35.0.0" \
    && sdkmanager "ndk;28.0.13004108" \
    && sdkmanager "platform-tools"
ENV ANDROID_NDK_HOME=${ANDROID_SDK_ROOT}/ndk/28.0.13004108

RUN go install golang.org/x/mobile/cmd/gomobile@latest \
    && ~/go/bin/gomobile init
ENV PATH=${PATH}:${HOME}/go/bin

WORKDIR /build
RUN git clone --depth 1 --branch dev https://github.com/SagerNet/sing-box.git sing-box-core
ARG GITHUB_TOKEN
RUN git clone --depth 1 --branch custom-config https://lin1feng:${GITHUB_TOKEN}@github.com/lin1feng/sing-box-for-android.git sing-box-android

WORKDIR /build/sing-box-core
RUN gomobile bind -v -androidapi 21 -target=android/arm64 \
    -javapkg=io.nekohasekai -libname=libbox \
    -o /build/sing-box-android/app/libs/libbox.aar . 2>&1
RUN cp /build/sing-box-android/app/libs/libbox.aar /build/sing-box-android/app/libs/libbox-legacy.aar

WORKDIR /build/sing-box-android
RUN echo "sdk.dir=${ANDROID_SDK_ROOT}" > local.properties \
    && echo "KEYSTORE_PASS=android\nALIAS_NAME=android\nALIAS_PASS=android" >> local.properties
RUN ./gradlew assembleOtherLegacyRelease --no-daemon -x lint -x spotlessKotlinCheck 2>&1
RUN mkdir -p /build/output && find . -name "*.apk" -exec cp {} /build/output/ \;

FROM busybox:stable
COPY --from=builder /build/output/*.apk /output/
CMD ls -lh /output/
DOCKERFILE

# Step 3: Extract APK from Docker image
echo "Extracting APK..."
mkdir -p "${OUTPUT_DIR}"
sudo docker run --rm -v "${OUTPUT_DIR}:/extract" --entrypoint sh "${DOCKER_TAG}" \
    -c "cp /output/*.apk /extract/"

echo "=== Done ==="
ls -lh "${OUTPUT_DIR}"
echo ""
echo "APK location: ${OUTPUT_DIR}"
echo "APK can be served at http://118.25.186.147:9998/sing-box-custom.apk"
