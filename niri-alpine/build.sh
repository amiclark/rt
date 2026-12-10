#!/bin/sh
# Build anland-patched niri for Alpine 3.24 (musl, aarch64).
# Mirrors SuperTurtleDev/anland producers/niri (legacy 457a396) Arch_v5 recipe,
# with Alpine's own niri packaging choices (systemd feature off).
# Runs INSIDE an alpine:3.24 container; workspace (repo root) mounted at /ws.
set -eu

ANLAND_REF=457a396b8ecb615e82978eb2081cb77a71b6037d
NIRI_REF=8ed0da44d974c32c6877d2f4630c314da0717ecb
SMITHAY_REF=ff5fa7df392cecfba049ffed55cdaa4e98a8e7ef

echo '==> Installing build dependencies'
apk add --no-cache git patch cmake ninja pkgconf build-base rust cargo \
    clang20-libclang eudev-dev glib-dev libdisplay-info-dev libinput-dev \
    libseat-dev libxkbcommon-dev mesa-dev pango-dev pipewire-dev wayland-dev \
    wayland-protocols cairo-dev pixman-dev dbus-dev curl tar xz

echo '==> Fetching pinned sources'
git init -q anland
git -C anland fetch -q --depth 1 https://github.com/SuperTurtleDev/anland.git "$ANLAND_REF"
git -C anland checkout -q FETCH_HEAD

git init -q niri
git -C niri fetch -q --depth 1 https://github.com/niri-wm/niri.git "$NIRI_REF"
git -C niri checkout -q FETCH_HEAD

git init -q smithay-latest
git -C smithay-latest fetch -q --depth 1 https://github.com/Smithay/smithay.git "$SMITHAY_REF"
git -C smithay-latest checkout -q FETCH_HEAD

echo '==> Applying anland patches'
patch --batch --forward --fuzz=2 --no-backup-if-mismatch -Np1 -d niri \
    -i anland/producers/niri/Arch_v5/niri.patch
patch --batch --forward --fuzz=2 --no-backup-if-mismatch -Np1 -d smithay-latest \
    -i anland/producers/niri/Arch_v5/smithay.patch
mkdir -p niri/src/backend/anland
cp anland/producers/niri/anland_backend/*.rs niri/src/backend/anland/

echo '==> Building the C bridge (libanland_niri_bridge + libdisplay_producer)'
cmake -S anland/producers/niri/anland_backend -B bridge-build \
    -DCMAKE_BUILD_TYPE=Release -GNinja
cmake --build bridge-build

echo '==> Building niri (rust, musl)'
export ANLAND_NIRI_BRIDGE_BUILD="$PWD/bridge-build"
(
    cd niri
    # Alpine containers have no systemd; match Alpine's own niri packaging.
    cargo build --release --locked --no-default-features \
        --features dbus,xdp-gnome-screencast
)

echo '==> Smoke test'
export LD_LIBRARY_PATH="$PWD/bridge-build:$PWD/bridge-build/common/libdisplay_producer"
niri/target/release/niri --version

echo '==> Packaging'
mkdir -p pkg/usr/bin pkg/usr/lib pkg/usr/share/doc/niri-anland out
install -m755 niri/target/release/niri pkg/usr/bin/niri-anland
install -m755 bridge-build/libanland_niri_bridge.so pkg/usr/lib/
install -m755 bridge-build/common/libdisplay_producer/libdisplay_producer.so pkg/usr/lib/
install -m644 niri/resources/default-config.kdl pkg/usr/share/doc/niri-anland/
install -m755 niri-alpine/anland-niri-session pkg/usr/bin/
install -m644 niri-alpine/INSTALL.md pkg/usr/share/doc/niri-anland/

{
    echo '== niri-anland --version =='
    niri/target/release/niri --version
    echo
    echo '== ldd /usr/bin/niri-anland =='
    ldd pkg/usr/bin/niri-anland
    echo
    echo '== ldd /usr/lib/libanland_niri_bridge.so =='
    ldd pkg/usr/lib/libanland_niri_bridge.so
    echo
    echo '== ldd /usr/lib/libdisplay_producer.so =='
    ldd pkg/usr/lib/libdisplay_producer.so
} > out/build-info.txt

tar -C pkg --owner=0 --group=0 -cJf out/niri-anland-alpine3.24-aarch64.tar.xz usr
sha256sum out/niri-anland-alpine3.24-aarch64.tar.xz \
    | sed 's|out/||' > out/niri-anland-alpine3.24-aarch64.tar.xz.sha256
cp niri-alpine/INSTALL.md out/

echo '==> Done'
ls -lh out/
