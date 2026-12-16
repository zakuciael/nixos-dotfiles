{
  stdenvNoCC,
  fetchurl,
  unzip,
  ghidra-bin,
}:
let
  inherit (import ../release.nix) release version;
in
stdenvNoCC.mkDerivation {
  pname = "ghidra-mcp-extension";
  inherit version;
  src = fetchurl {
    url = "${release}/GhidraMCP-${version}.zip";
    hash = "sha256-au1fp/p+HtIGzJ3pLJcpJT3mYcr1x49agKhMpJ9eKpQ=";
  };
  nativeBuildInputs = [ unzip ];
  installPhase = ''
    runHook preInstall
    grep -Fx 'version=${ghidra-bin.version}' extension.properties
    test -f lib/GhidraMCP-${version}.jar
    cp -r . "$out"
    runHook postInstall
  '';
  meta.homepage = "https://github.com/bethington/ghidra-mcp";
}
