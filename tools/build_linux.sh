#!/usr/bin/env bash
# Builds Hoshi for Linux in dist: an AppImage that brings its own mpv, and
# packages for Debian and Ubuntu, Fedora and openSUSE, and Arch and Manjaro.
#
# Run it on Debian 12: what is built there also runs on everything newer.
# Besides Flutter it needs build-essential, clang, lld, llvm, cmake,
# ninja-build, pkg-config, libgtk-3-dev,
# libmpv-dev, libsecret-1-dev, patchelf, squashfs-tools, imagemagick, curl and
# nfpm. ANILIST_CLIENT_ID and MAL_CLIENT_ID are optional, as in build_apk.sh.
set -euo pipefail
cd "$(dirname "$0")/.."
VERSION=$(sed -nE 's/^version: ([0-9]+\.[0-9]+\.[0-9]+)$/\1/p' apps/hoshi/pubspec.yaml)
export VERSION
[ -n "$VERSION" ] || { echo "The version in pubspec.yaml must look like 1.2.3" >&2; exit 1; }

(cd apps/hoshi && flutter build linux --release \
  --dart-define=ANILIST_CLIENT_ID="${ANILIST_CLIENT_ID:-}" \
  --dart-define=MAL_CLIENT_ID="${MAL_CLIENT_ID:-}")

work=build/linux-package
rm -rf "$work"
mkdir -p "$work/icons" dist
cp -a apps/hoshi/build/linux/x64/release/bundle "$work/hoshi"
# Only Android has use for the bridge to Java.
rm -f "$work/hoshi/lib/libdartjni.so"
strip --strip-unneeded "$work/hoshi/hoshi" "$work"/hoshi/lib/*.so
# The plugins would look for others in the folder where they were built.
for file in "$work"/hoshi/lib/*.so; do patchelf --set-rpath '$ORIGIN' "$file"; done
picture=apps/hoshi/macos/Runner/Assets.xcassets/AppIcon.appiconset/app_icon_1024.png
for size in 48 64 128 256 512; do
  mkdir -p "$work/icons/${size}x$size/apps"
  convert "$picture" -resize "${size}x$size" "$work/icons/${size}x$size/apps/dev.hoshi.hoshi.png"
done

for kind in deb rpm archlinux; do
  case $kind in archlinux) end=pkg.tar.zst ;; *) end=$kind ;; esac
  nfpm package --config packaging/linux/nfpm.yaml --packager $kind \
    --target "dist/hoshi-$VERSION-linux-x86_64.$end"
done

# The AppImage. It brings mpv and all that mpv needs, but neither the desktop's
# own libraries nor the graphics drivers, which have to be those of the system.
system='^(ld-linux.*|lib(c|m|dl|rt|pthread|util|resolv|stdc\+\+|gcc_s|z|expat|ffi|png16|pcre2-8|mount|blkid|uuid)|lib(GL|EGL|GLX|GLESv2|GLdispatch|OpenGL|glapi|drm|gbm|epoxy)|libX(11|11-xcb|ext|i|fixes|cursor|damage|composite|randr|inerama|render|au|dmcp|xf86vm)|libxcb(-render|-shm|-dri2|-dri3|-present|-sync|-xfixes|-glx|-randr)?|lib(xshmfence|xkbcommon|wayland-client|wayland-cursor|wayland-egl|wayland-server)|lib(gtk|gdk|gdk_pixbuf|glib|gobject|gio|gmodule|gthread|pango|pangocairo|pangoft2|cairo|cairo-gobject|atk|atk-bridge|atspi|harfbuzz|freetype|fontconfig|fribidi|graphite2|dbus|systemd|asound)(-[0-9.]+)?)\.so'
app="$work/AppDir"
mkdir -p "$app/usr/lib"
cp -a "$work/hoshi" "$app/usr/lib/hoshi"
libs="$app/usr/lib/hoshi/lib"
bring() {
  ldd "$1" | awk '$2 == "=>" && $3 ~ /^\// { print $1, $3 }' | while read -r name path; do
    [[ "$name" =~ $system ]] && continue
    case $path in *"/hoshi/lib/"*) continue ;; esac
    [ -e "$libs/$name" ] || cp -L "$path" "$libs/$name"
  done
}
# ldd names what is needed all the way down.
for file in "$libs"/*.so; do bring "$file"; done
for file in "$libs"/*.so*; do
  chmod u+w "$file"
  patchelf --force-rpath --set-rpath '$ORIGIN' "$file"
done
ln -s usr/lib/hoshi/hoshi "$app/AppRun"
cp packaging/linux/dev.hoshi.hoshi.desktop "$app"
cp "$work/icons/256x256/apps/dev.hoshi.hoshi.png" "$app"
ln -s dev.hoshi.hoshi.png "$app/.DirIcon"

# The part that opens it, of a fixed version.
runtime=$work/runtime
curl -fsSL --retry 3 -o "$runtime" https://github.com/AppImage/type2-runtime/releases/download/20251108/runtime-x86_64
echo "2fca8b443c92510f1483a883f60061ad09b46b978b2631c807cd873a47ec260d  $runtime" | sha256sum --check --quiet
mksquashfs "$app" "$work/files" -root-owned -noappend -comp zstd -quiet -no-progress
image="dist/hoshi-$VERSION-linux-x86_64.AppImage"
cat "$runtime" "$work/files" > "$image"
chmod +x "$image"
ls -l dist
