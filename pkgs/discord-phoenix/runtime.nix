# Shared runtime dependency sets for native (autoPatchelf) and FHS packaging.
# Keep these in sync: missing entries break CEF helpers or Sunbird's dlopen'd libs.
{
  lib,
  stdenv,
  alsa-lib,
  at-spi2-core,
  cairo,
  cacert,
  cups,
  curl,
  dbus,
  expat,
  fontconfig,
  gdk-pixbuf,
  glib,
  gobject-introspection,
  gst_all_1,
  gtk3,
  harfbuzz,
  krb5,
  libayatana-appindicator,
  libgbm,
  libglvnd,
  libnotify,
  libpulseaudio,
  libva,
  libx11,
  libxcb,
  libxcomposite,
  libxcursor,
  libxdamage,
  libxext,
  libxfixes,
  libxkbcommon,
  libxrandr,
  mesa,
  nspr,
  nss,
  pango,
  pciutils,
  pipewire,
  python3,
  speechd-minimal,
  systemdLibs,
  vulkan-loader,
  wayland,
  wl-clipboard,
  xclip,
  xdg-utils,
  zenity,
}:

rec {
  # DT_NEEDED by the host / CEF helper / libcef.
  linked = [
    alsa-lib
    at-spi2-core
    cairo
    cups.lib
    dbus.lib
    expat
    glib
    libgbm
    libpulseaudio
    libx11
    libxcb
    libxcomposite
    libxdamage
    libxext
    libxfixes
    libxkbcommon
    libxrandr
    nspr
    nss
    pango
    systemdLibs
    stdenv.cc.cc.lib
  ];

  # dlopen'd at runtime by Phoenix, CEF, or Sunbird (libphoenix).
  # Sunbird loads these by soname via dlopen (see crates/runtime-desktop/src/fetch/curl.rs),
  # so LD_LIBRARY_PATH / FHS /lib must expose them — host RUNPATH alone is not enough.
  dlopen = [
    curl.out
    fontconfig
    gdk-pixbuf
    gst_all_1.gstreamer
    gtk3
    krb5.lib
    libayatana-appindicator
    libglvnd
    libva
    libxcursor
    pciutils
    pipewire
    speechd-minimal
    vulkan-loader
    wayland
  ];

  gstPlugins = with gst_all_1; [
    gst-plugins-base
    gst-plugins-good
    gst-plugins-bad
    gst-libav
  ];

  # Sunbird's Linux tray spawns `python3 -I -c …` with PyGObject + AppIndicator
  # (crates/ui-desktop/src/linux.rs). Isolate the env so `-I` still finds gi.
  trayPython = python3.withPackages (ps: [ ps.pygobject3 ]);

  # Host helpers Sunbird/Discord invoke by PATH name.
  tools = [
    trayPython
    libnotify # notify-send
    pciutils
    wl-clipboard # wl-copy
    xclip
    xdg-utils
    zenity
  ];

  # GObject typelibs for the tray's `gi.require_version(...)` (Gtk pulls Pango/Atk/…).
  gir = [
    at-spi2-core
    gdk-pixbuf
    gobject-introspection
    gtk3
    harfbuzz
    libayatana-appindicator
    pango
  ];

  giTypelibPath = lib.makeSearchPathOutput "lib" "lib/girepository-1.0" gir;

  # Everything that must appear in an FHS /lib tree.
  all = linked ++ dlopen ++ gstPlugins ++ gir ++ [ mesa ];

  libraryPath = lib.makeLibraryPath (linked ++ dlopen);

  # Discord/CEF and Sunbird's libcurl need an explicit CA bundle on NixOS.
  sslCertFile = "${cacert}/etc/ssl/certs/ca-bundle.crt";
}
