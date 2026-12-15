{
  pkgs,
  lib ? pkgs.lib,
}:

pkgs.mkShell {
  packages = with pkgs; [
    nodejs_22
    pkg-config
    python3
    gnumake
    gcc
    fuse3
    sqlite
    gnupg
  ];

  shellHook = ''
    # fuse3 above puts a non-setuid fusermount3 on PATH; unmounting with it
    # fails with EPERM. Prefer the NixOS setuid wrapper when present.
    if [ -d /run/wrappers/bin ]; then
      export PATH="/run/wrappers/bin:$PATH"
    fi

    export PKG_CONFIG_PATH="${
      lib.makeSearchPath "lib/pkgconfig" [
        pkgs.fuse3.dev
        pkgs.sqlite.dev
      ]
    }:''${PKG_CONFIG_PATH:-}"

    export LD_LIBRARY_PATH="${
      lib.makeLibraryPath [
        pkgs.fuse3
        pkgs.sqlite
        pkgs.stdenv.cc.cc.lib
      ]
    }:''${LD_LIBRARY_PATH:-}"

    echo "protondrive-nemo dev shell"
    echo "  node: $(node --version)  npm: $(npm --version)"
    echo "  deps:  see README.md"
    echo "  Build: npm ci --ignore-scripts, then npm rebuild @cocalc/fuse-native better-sqlite3 --build-from-source"
    echo "  build: npm run build"
    echo "  test:  npm test   (tier 2: npm run test:mount)"
  '';
}
