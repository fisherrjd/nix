# omlx: the oMLX inference server (github.com/jundot/omlx), headless.
# Built with cobi's uv2nix wrapper (jacobi.uv-nix) from the uv.lock next to
# this file. aarch64-darwin only. The mlx and mlx-metal wheels from PyPI carry
# the Metal kernels (nixpkgs' own mlx is built without Metal). oMLX's optional
# custom kernels need Apple's closed `metal` compiler, which the Nix sandbox
# lacks, so they are NOT built here.
# Overrides ported from agent-stacks/agent-pkgs pkgs/omlx
# (MIT, Copyright (c) 2026 Flox).
{ lib
, stdenvNoCC
, makeBinaryWrapper
, jacobi
}:
let
  # cobi's interpreter, so the python set and its build hooks come from one nixpkgs
  python = jacobi.python313;
  inherit (python) sitePackages;

  lock = lib.importTOML ./uv.lock;
  inherit (lib.findFirst (p: p.name == "omlx") (throw "omlx is not in uv.lock") lock.package) version;

  pyprojectOverrides = final: prev:
    let
      addSetuptools = pkg: pkg.overrideAttrs (old: {
        nativeBuildInputs = (old.nativeBuildInputs or [ ]) ++ final.resolveBuildSystem { setuptools = [ ]; };
      });
    in
    {
      # Git sources: uv does not record their build requirements in the lock,
      # so uv2nix builds them without setuptools.
      mlx-audio = addSetuptools prev.mlx-audio;
      mlx-embeddings = addSetuptools prev.mlx-embeddings;
      mlx-vlm = addSetuptools prev.mlx-vlm;
      omlx = addSetuptools prev.omlx;
      # mlx-lm takes its version from git through setuptools-scm, and the
      # fetched source has no .git, so the locked version is handed over.
      mlx-lm = prev.mlx-lm.overrideAttrs (old: {
        nativeBuildInputs = (old.nativeBuildInputs or [ ]) ++ final.resolveBuildSystem {
          setuptools = [ ];
          setuptools-scm = [ ];
        };
        env = (old.env or { }) // {
          SETUPTOOLS_SCM_PRETEND_VERSION = prev.mlx-lm.version;
        };
      });

      # PyPI sdists that declare no build system.
      docopt = addSetuptools prev.docopt;
      jieba = addSetuptools prev.jieba;

      # Same, and it reads its own version through pkg_resources at import
      # time, which setuptools 82 dropped (pyproject.toml lifts mlx-audio's
      # setuptools<81 cap). Swapped for importlib.metadata.
      webrtcvad = (addSetuptools prev.webrtcvad).overrideAttrs (old: {
        postPatch = (old.postPatch or "") + ''
          substituteInPlace webrtcvad.py \
            --replace-fail \
              "import pkg_resources" \
              "import importlib.metadata" \
            --replace-fail \
              "pkg_resources.get_distribution('webrtcvad').version" \
              "importlib.metadata.version('webrtcvad')"
        '';
      });

      # The mlx wheel's core .so loads @loader_path/lib/libmlx.dylib, which
      # ships in the separate mlx-metal wheel. @loader_path resolves through
      # the venv symlink to mlx's own store path, so the dylibs are copied in.
      mlx = prev.mlx.overrideAttrs (old: {
        postInstall = (old.postInstall or "") + ''
          mkdir -p $out/${sitePackages}/mlx/lib
          cp -r ${final.mlx-metal}/${sitePackages}/mlx/lib/. $out/${sitePackages}/mlx/lib/
        '';
      });
    };

  # bin/python here imports oMLX's MLX; exposed as passthru.venv.
  venv = jacobi.uv-nix.mkEnv {
    name = "omlx";
    inherit python pyprojectOverrides;
    workspaceRoot = ./.;
    gitignore = false;
    # MLX needs macOS 15, and some deps publish only macosx_15_0 wheels.
    darwinSdkVersion = "15.0";
  };
in
# Only bin/omlx: the venv's bin/ also holds python and every dependency's scripts.
stdenvNoCC.mkDerivation {
  pname = "omlx";
  inherit version;

  dontUnpack = true;
  nativeBuildInputs = [ makeBinaryWrapper ];

  installPhase = ''
    runHook preInstall
    mkdir -p $out/bin
    makeBinaryWrapper ${venv}/bin/omlx $out/bin/omlx
    runHook postInstall
  '';

  # Upstream's tests need a GPU and models, so the check starts the CLI and
  # imports the server module (mlx-lm, mlx-vlm, mlx-audio) and webrtcvad.
  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    HOME=$(mktemp -d) $out/bin/omlx --version | grep -F ${version}
    HOME=$(mktemp -d) $out/bin/omlx serve --help > /dev/null
    HOME=$(mktemp -d) ${venv}/bin/python -I -c "import omlx.server"
    ${venv}/bin/python -I -c "import webrtcvad; webrtcvad.Vad(2)"
    runHook postInstallCheck
  '';

  passthru = { inherit venv; };

  meta = {
    description = "LLM inference server for Apple silicon, built on MLX";
    homepage = "https://github.com/jundot/omlx";
    changelog = "https://github.com/jundot/omlx/releases/tag/v${version}";
    license = lib.licenses.asl20;
    mainProgram = "omlx";
    platforms = [ "aarch64-darwin" ];
  };
}
