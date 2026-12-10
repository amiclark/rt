# anland on Alpine 3.24 — niri-anland + mesa-for-android-container

Two artifacts from this workflow:

1. **`alpine-3.24-anland-niri-aarch64.tar.xz`** — full rootfs, ready to import
   (LXC manager, Droidspaces, chroot).
2. **`niri-anland-alpine3.24-aarch64.tar.xz`** — compositor package only
   (extract over an existing Alpine 3.24).

Build provenance: anland `legacy` @ `457a396b` (producers/niri Arch_v5 recipe),
niri @ `8ed0da44` (v26.04 lineage), smithay @ `ff5fa7df` + anland text-input
backport, cargo features `dbus,xdp-gnome-screencast` (systemd feature off — no
systemd in the container). Built on Alpine 3.24, musl, native aarch64.

## 1. The rootfs

Contains: Alpine 3.24 base (OpenRC, openssh, git, curl, htop), the
niri-anland compositor + `anland-niri-session` launcher,
mesa-for-android-container (freedreno GL + turnip Vulkan on kgsl), alacritty,
fuzzel, waybar, pipewire + wireplumber, dejavu fonts, mesa-utils.

### First boot (after import)

1. Android side: the matching `virtual-drm-daemon` module and the anland
   consumer app must be installed and running (the same ones the Debian
   container uses).
2. Bind the daemon socket into the container:

   ```text
   /data/local/tmp/display_daemon.sock -> /run/display.sock
   ```

   Same bind as the Debian container. If the daemon restarts, the socket
   inode changes — rebind before starting a session.
3. Create a normal user (the compositor shouldn't run as root):

   ```sh
   adduser -D ami
   ```

4. Audio (optional, run as that user): `pipewire &` then `wireplumber &`.
5. Start the session as that user:

   ```sh
   anland-niri-session
   ```

   Launcher: fuzzel (`Mod+D` in the default config), terminal: alacritty.
   Config lives at `~/.config/niri/config.kdl`
   (default at `/usr/share/doc/niri-anland/default-config.kdl`).

### GPU check

```sh
MESA_LOADER_DRIVER_OVERRIDE=kgsl eglinfo -B
```

should show `freedreno` / `FD610` (the launcher exports the override anyway).

## 2. The compositor-only package

Contents: `/usr/bin/niri-anland`, `/usr/lib/libanland_niri_bridge.so`,
`/usr/lib/libdisplay_producer.so`, `/usr/bin/anland-niri-session`,
`/usr/share/doc/niri-anland/default-config.kdl`.

Install over an existing Alpine 3.24:

```sh
# runtime deps
apk add mesa mesa-dri-gallium mesa-egl mesa-gbm mesa-gl mesa-gles \
    mesa-vulkan-freedreno libdrm libinput libseat libxkbcommon pango glib \
    libdisplay-info pipewire eudev-libs wayland-libs-server \
    wayland-libs-client dbus-libs

# GPU stack: mesa-for-android-container (alpine_3.24_arm64 suffix)
tar -zxvf mesa-for-android-container*alpine_3.24_arm64*.tar.gz -C /

# this package
tar -xJf niri-anland-alpine3.24-aarch64.tar.xz -C /
```

Then the same socket bind + `anland-niri-session` as above.
