{
  lib,
  fetchFromGitHub,
  python3Packages,
}:
python3Packages.buildPythonApplication {
  pname = "imhex-mcp-server";
  version = "2.0.0";
  pyproject = true;

  src = fetchFromGitHub {
    owner = "zakuciael";
    repo = "imhexMCP";
    rev = "9fa5d0a512dc708faf942d8f94ef8c71f6564fb7";
    hash = "sha256-EC9vUf0oIs6LAHuwoGmpsmfeX6fUI7gHovpUPMV7T/U=";
  };

  build-system = [ python3Packages.hatchling ];
  dependencies = with python3Packages; [
    mcp_1
    orjson
    zstandard
  ];

  pythonImportsCheck = [ "imhex_mcp.enhanced_client" ];

  nativeCheckInputs = [ python3Packages.unittestCheckHook ];
  preCheck = ''
    export IMHEX_MCP_SERVER="$out/bin/imhex-mcp-server"
  '';
  unittestFlags = [
    "-s"
    "mcp-server"
    "-p"
    "test_offline_startup.py"
  ];

  meta = {
    description = "Model Context Protocol server for ImHex";
    homepage = "https://github.com/zakuciael/imhexMCP";
    license = lib.licenses.gpl2Plus;
    mainProgram = "imhex-mcp-server";
    platforms = lib.platforms.linux ++ lib.platforms.darwin;
  };
}
