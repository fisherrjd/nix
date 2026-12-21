{ lib
, stdenv
, fetchurl
, autoPatchelfHook
, refresh_antigravity_cli_latest
}:

let
  # version, buildId and hashes are rewritten in place by
  # refresh_antigravity_cli_latest (overlays/pog/refresh.nix); CI runs it nightly.
  # To pin: --version X
  version = "1.6.2";
  # release URLs are keyed by "<version>-<buildId>"; the id comes from the
  # release's manifest.json
  buildId = "5778170989903872";

  # Prebuilt Go binary from Google's release bucket. Hashes are the manifest's
  # own sha512 values, converted to SRI.
  platformMap = {
    aarch64-darwin = {
      manifestPlatform = "darwin-arm";
      file = "cli_mac_arm64.tar.gz";
      hash = "sha512-3tjehf9VRHfjjR2HhsRjed/oFMXq6XgaVM77Su5YleN+NfLLuHv5heYq/WyI9bYmGeUf9MkYBTFo74LWmQzy/w==";
    };
    x86_64-linux = {
      manifestPlatform = "linux-x64";
      file = "cli_linux_x64.tar.gz";
      hash = "sha512-Yzxo1ZkePdD/1buTilJTl5nIXHCKsW9jq3TY2mWY8ZBAJL79SSpW6Ixe/0LfNt8b22otgLSI5qKgfW6htpkGYw==";
    };
  };

  platform = platformMap.${stdenv.hostPlatform.system}
    or (throw "Unsupported system: ${stdenv.hostPlatform.system}");

  src = fetchurl {
    url = "https://storage.googleapis.com/antigravity-public/antigravity-cli/${version}-${buildId}/${platform.manifestPlatform}/${platform.file}";
    inherit (platform) hash;
  };
in
stdenv.mkDerivation {
  pname = "antigravity-cli-latest";
  inherit version src;

  # the tarball holds the bare binary, no top-level directory
  sourceRoot = ".";

  nativeBuildInputs = lib.optionals stdenv.hostPlatform.isLinux [ autoPatchelfHook ];

  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall
    install -Dm755 antigravity $out/bin/agy
    runHook postInstall
  '';

  passthru = {
    updateScript = refresh_antigravity_cli_latest;
    # read by the update script, so the platform list lives in one place
    manifestPlatforms = lib.mapAttrs (_: p: p.manifestPlatform) platformMap;
  };

  meta = {
    description = "Antigravity CLI - Google's terminal coding agent";
    homepage = "https://antigravity.google";
    changelog = "https://antigravity.google/changelog";
    license = lib.licenses.unfree;
    mainProgram = "agy";
    platforms = lib.attrNames platformMap;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
}
