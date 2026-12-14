# Shared runtime dependency sets for native (autoPatchelf) and FHS packaging.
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
  gst_all_1,
  gtk3,
  krb5,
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
  speechd-minimal,
  systemdLibs,
  vulkan-loader,
  wayland,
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

  # dlopen'd at runtime by Phoenix, CEF helpers, or media processes.
  dlopen = [
    curl.out
    fontconfig
    gdk-pixbuf
    gst_all_1.gstreamer
    gst_all_1.gst-plugins-base # libgstapp / libgstvideo / libgstallocators / libgstaudio
    gst_all_1.gst-plugins-bad # libgstva
    gtk3
    krb5.lib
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

  tools = [
    libnotify # notify-send
    pciutils
    xdg-utils
    zenity
  ];

  libraryPath = lib.makeLibraryPath (linked ++ dlopen);

  # Discord/CEF need an explicit CA bundle on NixOS.
  sslCertFile = "${cacert}/etc/ssl/certs/ca-bundle.crt";
}
