{
  fetchurl,
  python3Packages,
}:
let
  inherit (import ../release.nix) release version;

  # The bridge needs the 2.3 SDK. Keep both wheels local to this application.
  sdkWheel =
    name: hash: dependencies:
    python3Packages.buildPythonPackage {
      pname = name;
      version = "2.3.0";
      format = "wheel";
      src = python3Packages.fetchPypi {
        pname = name;
        version = "2.3.0";
        format = "wheel";
        python = "py3";
        dist = "py3";
        inherit hash;
      };
      inherit dependencies;
      pythonImportsCheck = [ name ];
    };
  types =
    sdkWheel "mcp_types" "sha256-lo79va7fqwatrkDTeKNDlfEJDFkh1L48nN4oOq922R0="
      python3Packages.mcp-types.dependencies;
  sdk =
    sdkWheel "mcp" "sha256-3QxEwInRZFPorjGjh3oAVNeiMUyqqB9eBUG5sXNLI3c="
      (python3Packages.mcp.override { mcp-types = types; }).dependencies;
in
python3Packages.buildPythonApplication {
  pname = "ghidra-mcp-server";
  inherit version;
  format = "wheel";
  src = fetchurl {
    url = "${release}/ghidra_mcp_bridge-${version}-py3-none-any.whl";
    hash = "sha256-9GPruoe3JKJTadkWFjEpHE9h5u0HeVU1rAVVI8+7xKw=";
  };
  dependencies = [
    sdk
    types
    python3Packages.pydantic
  ];
  pythonImportsCheck = [ "bridge_mcp_ghidra" ];
  meta = {
    homepage = "https://github.com/bethington/ghidra-mcp";
    mainProgram = "bridge-mcp-ghidra";
  };
}
