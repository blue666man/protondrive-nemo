{
  lib,
  buildNpmPackage,
  nodejs_22,
  fuse3,
  sqlite,
  gnupg,
  pkg-config,
  autoPatchelfHook,
  makeWrapper,
  stdenv,
}:

let
  pkg = lib.importJSON ../package.json;
in
buildNpmPackage {
  pname = "protondrive-nemo";
  inherit (pkg) version;

  src = lib.cleanSourceWith {
    src = ../.;
    filter =
      path: _type:
      let
        base = baseNameOf path;
      in
      !(builtins.elem base [
        "node_modules"
        "dist"
        ".git"
        ".direnv"
        "result"
      ]);
  };

  nodejs = nodejs_22;

  # Hash of the npm dependency tree; refresh with:
  #   FORCE_GIT_DEPS=true nix run nixpkgs#prefetch-npm-deps -- package-lock.json
  npmDepsHash = "sha256-ZFjhiEGFJOk/2BH9WzvHdZME+2fipQIPmTpxJZ2RtcA=";

  # @cocalc/fuse-native is a git dependency (our libfuse3 port, pinned by
  # commit). The fetcher refuses git deps with install scripts unless forced;
  # its only script is `install: node-gyp-build`, which never runs here
  # (--ignore-scripts below; the addon is rebuilt from source in postConfigure).
  # It also makes nixpkgs' patched pacote ignore failures while preparing the
  # git dep; that is safe because postConfigure rebuilds the addon from source
  # and checkPhase runs the tests.
  forceGitDeps = true;
  # npm writes into its cache when it installs a git dependency.
  makeCacheWritable = true;

  # No dependency's lifecycle scripts run (core-js, exifreader, esbuild
  # postinstalls); only the two native addons are built, below.
  npmRebuildFlags = [ "--ignore-scripts" ];

  nativeBuildInputs = [
    pkg-config
    autoPatchelfHook
    makeWrapper
  ];

  buildInputs = [
    fuse3
    sqlite
    stdenv.cc.cc.lib
  ];

  # Native addons (fuse-native, better-sqlite3) must compile against the
  # Nix-provided libraries; there is no network in the sandbox, so never
  # try to download prebuilt binaries.
  env.npm_config_build_from_source = "true";

  postConfigure = ''
    npm rebuild @cocalc/fuse-native better-sqlite3 --build-from-source --foreground-scripts
  '';

  # `npm run build` (esbuild bundle) is the default npmBuildScript.

  # The credentials store shells out to gpg; put it on PATH so `nix run`
  # doesn't depend on the caller's environment.
  postInstall = ''
    wrapProgram $out/bin/protondrive-nemo --prefix PATH : ${lib.makeBinPath [ gnupg ]}
  '';

  # Typecheck the sources (esbuild only strips types) and run the tier-1
  # tests (stub FUSE, fake Drive, throwaway GNUPGHOME).
  doCheck = true;
  nativeCheckInputs = [ gnupg ];
  checkPhase = ''
    runHook preCheck
    export HOME=$TMPDIR
    npm run typecheck
    npm test
    runHook postCheck
  '';

  meta = {
    description = pkg.description;
    homepage = "https://github.com/blue666man/protondrive-nemo";
    license = lib.licenses.mit;
    mainProgram = "protondrive-nemo";
    platforms = lib.platforms.linux;
  };
}
