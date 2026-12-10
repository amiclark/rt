#!/bin/sh
# Build RawTherapee 5.13 for Alpine 3.24 (musl, aarch64).
# 5.13 contains the fix for the static-init startup segfault that
# Alpine's packaged 5.12 hits with newer glibmm (upstream #7443).
# Runs INSIDE an alpine:3.24 container; workspace (repo root) at /ws.
set -eu

RT_VERSION=5.13

echo '==> Installing build dependencies'
# libtool/autoconf/automake/m4: RT 5.13 vendors LibRaw and builds it with autotools
apk add --no-cache build-base cmake samurai pkgconf curl tar xz git \
    libtool autoconf automake m4 \
    bzip2-dev exiv2-dev expat-dev fftw-dev glib-dev gtk+3.0-dev gtkmm3-dev \
    lcms2-dev lensfun-dev libcanberra-dev libiptcdata-dev libjpeg-turbo-dev \
    libjxl-dev libpng-dev libraw-dev librsvg-dev libsigc++-dev tiff-dev \
    zlib-dev

echo '==> Fetching source'
curl -sL -o "rawtherapee-${RT_VERSION}.tar.xz" \
    "https://github.com/RawTherapee/RawTherapee/releases/download/${RT_VERSION}/rawtherapee-${RT_VERSION}.tar.xz"
tar -xJf "rawtherapee-${RT_VERSION}.tar.xz"

echo '==> Configuring'
cmake -B build -G Ninja -S "rawtherapee-${RT_VERSION}" \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_INSTALL_PREFIX=/usr \
    -DCMAKE_C_FLAGS="-mcpu=cortex-a73" \
    -DCMAKE_CXX_FLAGS="-mcpu=cortex-a73 -include iostream" \
    -DCACHE_NAME_SUFFIX="${RT_VERSION}"

echo '==> Building'
cmake --build build --parallel -- -k 50

echo '==> Smoke test (static init + engine load, no display needed)'
set +e
./build/rawtherapee-cli >/dev/null 2>&1
rc=$?
set -e
if [ "$rc" -ge 128 ]; then
    echo "rawtherapee-cli died by signal (exit $rc)" >&2
    exit 1
fi
echo "    rawtherapee-cli exit code: $rc (clean, no signal)"

echo '==> Packaging'
mkdir -p pkg out-rt
DESTDIR="$PWD/pkg" cmake --install build

{
    echo '== rawtherapee-cli ldd =='
    ldd pkg/usr/bin/rawtherapee-cli
    echo
    echo '== rawtherapee ldd =='
    ldd pkg/usr/bin/rawtherapee
} > out-rt/build-info.txt

tar -C pkg --owner=0 --group=0 -cJf "out-rt/rawtherapee-${RT_VERSION}-musl-aarch64.tar.xz" usr
sha256sum "out-rt/rawtherapee-${RT_VERSION}-musl-aarch64.tar.xz" \
    | sed 's|out-rt/||' > "out-rt/rawtherapee-${RT_VERSION}-musl-aarch64.tar.xz.sha256"
cp photo-musl/INSTALL.md out-rt/

echo '==> Done'
ls -lh out-rt/
