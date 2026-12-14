{ lib, ... }:
{
  updateScript = "overlays/t3code/update.sh";

  overlays = lib.singleton (
    final: prev:
    let
      inherit (final) stdenv;

      # Prefetched by update.sh (src / pnpm / Rust helper cargo hashes).
      version = "0.1.16";
      srcHash = "sha256-g7iwYrCBnxcIZ/oOC7JmHyY3Z32dVq6R5j0+1MJtw8M=";
      pnpmDepsHash = "sha256-BOXiyB77KQ1Yp7/v5T50ptvXt66pxukpJD49RAS7X/k=";
      hyprlandCargoHash = "sha256-oki1DAzUJ/8YIFhaJlw2wOukiQMcAaexdJqxDcFXFW4=";
      kdeCargoHash = "sha256-ZbetrRAvnNLLS51IwR9xLb1NhnpFQB4J1ahn4CthJy0=";
      resourceMonitorCargoHash = "sha256-QartZALjE2BxgfKcV3CJjtG6oSNE/Vcbz2ESx1UrRbk=";

      src = final.fetchFromGitHub {
        owner = "pingdotgg";
        repo = "t3code";
        tag = "v${version}";
        hash = srcHash;
      };

      # SnapShot helpers are only staged by upstream's electron-builder pipeline.
      # The Nix build launches Electron unpackaged, so the desktop app looks under
      # libexec/t3code/native/<backend>-snap-shot/target/release/. Helpers must be
      # regular files (not symlinks): install copies their bytes into ~/.local/share.
      hyprlandSnapShot = final.callPackage ./hyprland-snap-shot.nix {
        inherit src version;
        cargoHash = hyprlandCargoHash;
      };
      kdeSnapShot = final.callPackage ./kde-snap-shot.nix {
        inherit src version;
        cargoHash = kdeCargoHash;
      };

      # nixpkgs' resource-monitor inherits src/version from unwrapped but keeps its
      # own cargoHash; bumping the overlay src without overriding that hash fails.
      t3code-resource-monitor = prev.t3code.resourceMonitor.overrideAttrs {
        inherit version src;
        cargoHash = resourceMonitorCargoHash;
        sourceRoot = "${src.name}/native/resource-monitor";
      };

      # Shared by unwrapped postInstall and the desktop symlinkJoin buildCommand.
      installCaptureHelpers = lib.optionalString stdenv.hostPlatform.isLinux ''
        install -Dm755 ${lib.getExe hyprlandSnapShot} \
          "$out"/libexec/t3code/native/hyprland-snap-shot/target/release/t3-hyprland-snap-shot
        # BSD protocol XML must ship with the binary distribution.
        rm -rf "$out"/libexec/t3code/native/hyprland-snap-shot/target/release/protocols
        cp -R ${src}/native/hyprland-snap-shot/protocols \
          "$out"/libexec/t3code/native/hyprland-snap-shot/target/release/protocols
        install -Dm755 ${lib.getExe kdeSnapShot} \
          "$out"/libexec/t3code/native/kde-snap-shot/target/release/t3-kde-snap-shot
      '';

      # Some upstream tags pin catalog: deps as resolved versions in pnpm-lock.yaml
      # while package.json still says catalog: (e.g. apps/server undici on v0.1.16).
      # nixpkgs' pnpm then fails frozen-lockfile installs with ERR_PNPM_OUTDATED_LOCKFILE.
      # Idempotent: no-op when the lockfile already matches.
      fixPnpmLockfileCatalogMismatch = ''
        if [[ -f apps/server/package.json && -f pnpm-lock.yaml ]] \
          && grep -qE '"undici"[[:space:]]*:[[:space:]]*"catalog:"' apps/server/package.json; then
          undici_catalog_spec=$(printf '%s\n' "        specifier: 'catalog:'")
          sed -i "/^      undici:\$/,/^        version:/{
            /^        specifier: 'catalog:'\$/b
            /^        specifier: \"catalog:\"\$/b
            /^        specifier: /c\\
$undici_catalog_spec
          }" pnpm-lock.yaml
        fi
      '';

      # T3 downloads an unpatched chrome-headless-shell under ~/.t3/tools; `t3 browser
      # setup` only installs Debian packages via apt. Prefix the wrapper so the
      # server (and the chrome child it spawns) can resolve the shell's .so deps.
      browserLibraryPath = lib.makeLibraryPath (
        with final;
        [
          alsa-lib
          at-spi2-atk
          at-spi2-core
          atk
          cairo
          cups
          dbus
          expat
          glib
          gtk3
          libdrm
          libgbm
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
        ]
      );

      t3code-unwrapped = prev.t3code.unwrapped.overrideAttrs (old: {
        inherit version src;

        # Cursor Agent SDK sessions often omit personal/slash-only skills from
        # the catalog, so `$skill` → `/skill` alone leaves the model hunting
        # under ~/.cursor/skills*. Pin discovered SKILL.md paths on invoke, and
        # use non-failing discover for the slash-menu snapshot.
        patches = (old.patches or [ ]) ++ [
          ./patches/cursor-skills-path-pin.patch
        ];

        pnpmDeps = old.pnpmDeps.override {
          inherit version src;
          hash = pnpmDepsHash;
          # fetchPnpmDeps uses raw src (unwrapped patches are not applied here).
          prePnpmInstall = fixPnpmLockfileCatalogMismatch;
        };

        # Replace nixpkgs' postPatch: its vite localhost → 127.0.0.1 substitute is
        # already upstream on this tag (--replace-fail would abort), and SPDX
        # templates ship under third-party-licenses/spdx/ in the source tree.
        #
        # Source builds leave T3 Connect disabled (`t3 connect` → "missing T3 Connect
        # public configuration") unless the public Clerk/relay identifiers are present
        # at build time. `.env.example` is the same public config official releases bake
        # in — not secrets (docs/operations/connect-setup.md).
        postPatch = ''
          if [[ -f .env.example && ! -f .env ]]; then
            cp .env.example .env
          fi
          ${fixPnpmLockfileCatalogMismatch}
        '';

        # Bake helpers into unwrapped so __dirname realpath lookups succeed.
        postInstall = (old.postInstall or "") + installCaptureHelpers;

        # node-pty 1.2.0 ships Linux prebuilds. With dontPatchELF, those *.node
        # addons get no RUNPATH for libstdc++, and Nixpkgs' Electron does not load
        # it either — so the desktop backend dies under ELECTRON_RUN_AS_NODE with
        # NodePtyModuleLoadError / libstdc++.so.6 missing. Patch only host-platform
        # addons; leave foreign-platform vendored binaries alone.
        # https://github.com/NixOS/nixpkgs/pull/570343
        # https://github.com/NixOS/nixpkgs/pull/569702
        #
        # @cursor/sdk-linux-* ships cursorsandbox without the executable bit under
        # pnpm; T3's Cursor SDK text-generation walk-up then hits EACCES.
        # PATH exposure is handled by the cursor-cli overlay; chmod covers in-tree lookup.
        postFixup =
          (old.postFixup or "")
          + lib.optionalString stdenv.hostPlatform.isLinux ''
            find "$out"/libexec/t3code -name '*.node' -path '*linux-${stdenv.hostPlatform.node.arch}*' \
              -exec patchelf --add-rpath ${lib.makeLibraryPath [ stdenv.cc.cc.lib ]} {} +
            find "$out"/libexec/t3code -path '*/@cursor/sdk-linux-*/bin/cursorsandbox' \
              -exec chmod +x {} +
          '';
      });
    in
    {
      t3code =
        (prev.t3code.override {
          inherit t3code-unwrapped t3code-resource-monitor;
        }).overrideAttrs
          (old: {
            nativeBuildInputs = (old.nativeBuildInputs or [ ]) ++ [ final.makeBinaryWrapper ];
            # nixpkgs' t3code uses symlinkJoin with __structuredAttrs; its wrap lives in
            # buildCommand (postBuild is already inlined), so append here.
            # symlinkJoin would otherwise leave store symlinks; SnapShot rejects those.
            buildCommand =
              (old.buildCommand or "")
              + lib.optionalString stdenv.hostPlatform.isLinux ''
                for program in "$out/bin"/*; do
                  # Drop ELECTRON_RUN_AS_NODE so t3code-desktop is not forced into
                  # Node mode when launched from an Electron/agent shell (which then
                  # hits require("electron") and tries to download into the store).
                  wrapProgram "$program" \
                    --prefix LD_LIBRARY_PATH : ${lib.escapeShellArg browserLibraryPath} \
                    --unset ELECTRON_RUN_AS_NODE
                done
                ${installCaptureHelpers}
              '';
          });

      t3-hyprland-snap-shot = hyprlandSnapShot;
      t3-kde-snap-shot = kdeSnapShot;
    }
  );
}
