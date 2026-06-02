# Dockerfile - Build custom sing-box APK with baked-in config
# Stage 1: Build libbox.aar (Go core)
FROM ubuntu:24.04 AS builder

ENV DEBIAN_FRONTEND=noninteractive

# Install base dependencies
RUN apt-get update && apt-get install -y --no-install-recommends \
    openjdk-17-jdk \
    wget \
    curl \
    unzip \
    git \
    ca-certificates \
    xz-utils \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/*

# Install Go
ENV GO_VERSION=1.23.4
RUN wget -q https://go.dev/dl/go${GO_VERSION}.linux-amd64.tar.gz -O /tmp/go.tar.gz \
    && tar -C /usr/local -xzf /tmp/go.tar.gz \
    && rm /tmp/go.tar.gz
ENV PATH=/usr/local/go/bin:${PATH}
ENV GOPATH=/go

# Install Android SDK cmdline-tools
ENV ANDROID_SDK_ROOT=/opt/android-sdk
ENV CMDLINE_TOOLS_VERSION=11076708
RUN mkdir -p ${ANDROID_SDK_ROOT}/cmdline-tools \
    && wget -q https://dl.google.com/android/repository/commandlinetools-linux-${CMDLINE_TOOLS_VERSION}_latest.zip -O /tmp/cmdline-tools.zip \
    && unzip -q /tmp/cmdline-tools.zip -d /tmp/cmdline-tools \
    && mv /tmp/cmdline-tools/cmdline-tools ${ANDROID_SDK_ROOT}/cmdline-tools/latest \
    && rm /tmp/cmdline-tools.zip

ENV PATH=${ANDROID_SDK_ROOT}/cmdline-tools/latest/bin:${PATH}

# Accept licenses and install SDK components
RUN yes | sdkmanager --licenses > /dev/null 2>&1 \
    && sdkmanager "platforms;android-35" \
    && sdkmanager "build-tools;35.0.0" \
    && sdkmanager "ndk;28.0.13004108" \
    && sdkmanager "platform-tools"

# Set Android NDK path
ENV ANDROID_NDK_HOME=${ANDROID_SDK_ROOT}/ndk/28.0.13004108

# Install gomobile
RUN go install golang.org/x/mobile/cmd/gomobile@latest \
    && ~/go/bin/gomobile init
ENV PATH=${PATH}:${HOME}/go/bin

# Clone sing-box core (Go) for libbox compilation
WORKDIR /build
RUN git clone --depth 1 --branch dev https://github.com/SagerNet/sing-box.git sing-box-core

# Clone the Android fork with custom config
RUN git clone --depth 1 --branch custom-config https://github.com/lin1feng/sing-box-for-android.git sing-box-android

# Build libbox.aar from sing-box core
WORKDIR /build/sing-box-core
# The Go module path for gomobile bind
RUN cd /build/sing-box-core && \
    gomobile bind -v \
    -androidapi 21 \
    -target=android/arm64 \
    -javapkg=io.nekohasekai \
    -libname=libbox \
    -o /build/sing-box-android/app/libs/libbox.aar \
    . 2>&1

# Also build legacy variant (minSdk 21 uses different AAR name)
RUN cp /build/sing-box-android/app/libs/libbox.aar /build/sing-box-android/app/libs/libbox-legacy.aar

# Build the APK
WORKDIR /build/sing-box-android

# Set up local.properties
RUN echo "sdk.dir=${ANDROID_SDK_ROOT}" > local.properties \
    && echo "KEYSTORE_PASS=android" >> local.properties \
    && echo "ALIAS_NAME=android" >> local.properties \
    && echo "ALIAS_PASS=android" >> local.properties

# Build release APK
RUN ./gradlew assembleOtherLegacyRelease --no-daemon -x lint -x spotlessKotlinCheck 2>&1

# Copy APK to output
RUN mkdir -p /build/output \
    && find . -name "*.apk" -exec cp {} /build/output/ \;

# Stage 2: minimal output
FROM busybox:stable
COPY --from=builder /build/output/*.apk /output/
CMD ["ls", "-lh", "/output/"]
