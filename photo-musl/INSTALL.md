# RawTherapee 5.13 + ART 1.26.11 — Alpine 3.24 musl builds

Native musl aarch64 builds, `-mcpu=cortex-a73` (Kryo 265 Gold = A73),
linked against Alpine 3.24 system libraries — no bundling, extract into the
anland Alpine container.

## Install (inside the anland Alpine container)

One-time runtime deps (exact Alpine 3.24 package names — verified):

```sh
apk add gtkmm3 exiv2-libs fftw-single-libs lensfun tiff libjxl \
    libcanberra-gtk3 libcanberra lcms2 libpng libraw librsvg libsigc++ \
    libiptcdata libgomp libstdc++ vulkan-loader
```

Then:

```sh
tar -xJf rawtherapee-5.13-musl-aarch64.tar.xz -C /     # rawtherapee + rawtherapee-cli
tar -xJf art-1.26.11-musl-aarch64.tar.xz -C /          # art + art-cli
```

Both are Wayland-native GTK3 apps — run them inside the niri session.

## Notes

- RawTherapee 5.13 contains the fix for the startup segfault Alpine's packaged
  5.12 hits with newer glibmm (static-init order fiasco, upstream issue #7443 —
  `ColorManagementParams` reading `options.rtSettings` before it exists).
- ART needs mimalloc; it is statically linked into the build (Alpine has no
  mimalloc package), no extra runtime dep.
- ART's Vulkan/turnip acceleration path (the ~3.3× denoise win on Adreno 610)
  is compiled in when Vulkan headers are present — they were. Runtime needs
  `vulkan-loader` + the turnip driver from mesa-for-android-container (both
  already in the rootfs). Verify in ART: Preferences → About / GPU settings.
- Config dirs: `~/.config/RawTherapee` and `~/.config/ART`.
- If a processing thread ever dies with a stack-overflow-ish segfault, try
  `export OMP_STACKSIZE=8M` before launching (musl's default thread stack is
  128 KB vs glibc's 8 MB).
