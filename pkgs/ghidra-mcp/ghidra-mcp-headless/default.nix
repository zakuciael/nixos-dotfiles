{
  writeShellApplication,
  ghidra-bin,
  ghidra-mcp-extension,
  openjdk25,
}:
writeShellApplication {
  name = "ghidra-mcp-headless";
  text = ''
    home=${ghidra-bin}/lib/ghidra
    jars=(${ghidra-mcp-extension}/lib/*.jar "$home"/Ghidra/{Framework,Features,Processors}/*/lib/*.jar)
    IFS=:
    exec ${openjdk25}/bin/java -Djava.awt.headless=true -Dghidra.home="$home" \
      -Dapplication.name=GhidraMCP -classpath "''${jars[*]}" \
      com.xebyte.headless.GhidraMCPHeadlessServer "$@"
  '';
}
