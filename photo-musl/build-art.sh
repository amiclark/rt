#!/bin/sh
# Build ART 1.26.11 for Alpine 3.24 (musl, aarch64).
# ART = Another RawTherapee (bitbucket.org/agriggio/art).
# Requires mimalloc, which Alpine does not package -> built from source.
# Runs INSIDE an alpine:3.24 container; workspace (repo root) at /ws.
set -eu

ART_TAG=1.26.11
MIMALLOC_TAG=v3.7.2

echo '==> Installing build dependencies'
apk add --no-cache build-base cmake samurai pkgconf curl tar xz git \
    bzip2-dev exiv2-dev expat-dev fftw-dev glib-dev gtk+3.0-dev gtkmm3-dev \
    lcms2-dev lensfun-dev libcanberra-dev libiptcdata-dev libjpeg-turbo-dev \
    libjxl-dev libpng-dev libraw-dev librsvg-dev libsigc++-dev tiff-dev \
    zlib-dev vulkan-headers vulkan-loader-dev opencolorio-dev glslang shaderc \
    simde-dev

echo '==> Building mimalloc'
git init -q mimalloc
git -C mimalloc fetch -q --depth 1 https://github.com/microsoft/mimalloc.git "$MIMALLOC_TAG"
git -C mimalloc checkout -q FETCH_HEAD
cmake -B mimalloc/build -S mimalloc -G Ninja \
    -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/usr -DMI_INSTALL_TOPLEVEL=ON
cmake --build mimalloc/build --parallel
cmake --install mimalloc/build

echo '==> Fetching ART source'
git init -q art
git -C art fetch -q --depth 1 https://bitbucket.org/agriggio/art.git "$ART_TAG"
git -C art checkout -q FETCH_HEAD

# Alpine fortify-headers' unistd.h swab wrapper clashes with art::engine::swab
# (__typeof__(swab) picks up ART's namespaced function -> compile error).
# Rename to art_swab: declaration (utils.h), definition (utils.cc), call sites.
sed -i 's/swab *(/art_swab(/g' art/src/engine/utils.h art/src/engine/utils.cc \
    art/src/engine/imageio.cc art/src/engine/dcraw.cc

echo '==> Configuring'
cmake -B build -G Ninja -S art \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_INSTALL_PREFIX=/usr \
    -DCMAKE_C_FLAGS="-mcpu=cortex-a73" \
    -DCMAKE_CXX_FLAGS="-mcpu=cortex-a73 -include iostream" \
    -DCACHE_NAME_SUFFIX="$ART_TAG" \
    -DENABLE_VULKAN=ON \
    -DENABLE_SIMDE=ON

echo '==> Building'
# -include iostream: 20+ ART sources use std::cout/cerr without including
# <iostream>; glibc builds get it transitively, Alpine's libstdc++ does not.
# -k 50: surface ALL compile errors in one run instead of dying at the first.
cmake --build build --parallel -- -k 50

echo '==> Smoke test (static init + engine load, no display needed)'
set +e
smoked=0
for b in build/src/art-cli build/src/ART-cli build/src/art build/src/ART; do
    if [ -x "$b" ]; then
        "./$b" >/dev/null 2>&1
        rc=$?
        if [ "$rc" -ge 128 ]; then
            echo "$b died by signal (exit $rc)" >&2
            exit 1
        fi
        echo "    $b exit code: $rc (clean, no signal)"
        smoked=1
        break
    fi
done
set -e
if [ "$smoked" -eq 0 ]; then
    echo 'no cli binary found in build/src:' >&2
    ls build/src >&2
    exit 1
fi

echo '==> Packaging'
mkdir -p pkg out-art
DESTDIR="$PWD/pkg" cmake --install build

BIN=$(ls pkg/usr/bin | head -20)
echo "installed binaries: $BIN" >> out-art/build-info.txt 2>/dev/null || { mkdir -p out-art; echo "installed binaries: $BIN" > out-art/build-info.txt; }
{
    echo
    for b in pkg/usr/bin/*; do
        echo "== ldd $b =="
        ldd "$b"
        echo
    done
} >> out-art/build-info.txt

tar -C pkg --owner=0 --group=0 -cJf "out-art/art-${ART_TAG}-musl-aarch64.tar.xz" usr
sha256sum "out-art/art-${ART_TAG}-musl-aarch64.tar.xz" \
    | sed 's|out-art/||' > "out-art/art-${ART_TAG}-musl-aarch64.tar.xz.sha256"
cp photo-musl/INSTALL.md out-art/

echo '==> Done'
ls -lh out-art/
