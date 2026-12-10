# niri-anland — Alpine 3.24, aarch64, musl

Anland-patched niri (Wayland compositor producer) built on Alpine 3.24 from:

- anland `legacy` @ `457a396b8ecb615e82978eb2081cb77a71b6037d` (producers/niri Arch_v5 recipe)
- niri @ `8ed0da44d974c32c6877d2f4630c314da0717ecb` (v26.04 lineage)
- smithay @ `ff5fa7df392cecfba049ffed55cdaa4e98a8e7ef` + anland text-input backport patch
- cargo features: `dbus,xdp-gnome-screencast` (systemd feature off — no systemd in the container)

Contents: `/usr/bin/niri-anland` (compositor), `/usr/lib/libanland_niri_bridge.so`,
`/usr/lib/libdisplay_producer.so`, `/usr/bin/anland-niri-session` (launcher with
the legacy KGSL env defaults), `/usr/share/doc/niri-anland/default-config.kdl`.

## Install (inside the Alpine container)

1. Runtime deps:

   ```sh
   apk add mesa libdrm libinput libseat libxkbcommon pango glib \
       libdisplay-info pipewire eudev-libs wayland-libs-server \
       wayland-libs-client dbus-libs
   ```

2. GPU stack: overwrite Mesa with the mesa-for-android-container build
   (github.com/lfdevs/mesa-for-android-container releases, file suffix
   `alpine_3.24_arm64` — freedreno GL + turnip Vulkan on kgsl):

   ```sh
   tar -zxvf mesa-for-android-container*alpine_3.24_arm64*.tar.gz -C /
   ldconfig
   ```

3. This package:

   ```sh
   tar -xJf niri-anland-alpine3.24-aarch64.tar.xz -C /
   ```

4. Display socket: bind the Android daemon socket as `/run/display.sock`
   (same bind your Debian/Droidspaces container uses):

   ```text
   /data/local/tmp/display_daemon.sock -> /run/display.sock
   ```

   The Android side needs the matching `virtual-drm-daemon` module and the
   anland consumer app installed and running. If the daemon restarts, the
   socket inode changes — rebind before starting a session.

5. Run as a normal user (not root):

   ```sh
   anland-niri-session
   ```

   Config lives at `~/.config/niri/config.kdl`
   (see `/usr/share/doc/niri-anland/default-config.kdl`).

Verify GPU inside the session: `glinfo`/`eglinfo` should show
`freedreno` / `FD610` with `MESA_LOADER_DRIVER_OVERRIDE=kgsl` (the launcher
exports it).
