"""Merge GhidraMCP into Ghidra's writable project window configuration."""

import sys
import tempfile
import xml.etree.ElementTree as ET
from pathlib import Path

PLUGIN = "com.xebyte.GhidraMCPPlugin"


def ensure(parent, tag, **attrs):
    for child in parent.findall(tag):
        if all(child.get(key) == value for key, value in attrs.items()):
            return child
    return ET.SubElement(parent, tag, attrs)


def configure(path, version):
    if path.is_symlink():
        raise ValueError(f"Refusing to replace a symlink at {path}")

    if path.exists():
        parser = ET.XMLParser(target=ET.TreeBuilder(insert_comments=True))
        root = ET.parse(path, parser).getroot()
        tool = root.find("./TOOL_CONFIG/TOOL")
        if root.tag != "FRONTEND" or tool is None:
            raise ValueError(f"Unexpected Ghidra configuration in {path}")
    else:
        root = ET.Element("FRONTEND", VERSION=version)
        config = ET.SubElement(root, "TOOL_CONFIG", CONFIG_NAME="NO_LONGER_USED")
        ET.SubElement(config, "ICON", LOCATION="view_detailed.png")
        tool = ET.SubElement(
            config, "TOOL", TOOL_NAME="Ghidra: NO ACTIVE PROJECT", INSTANCE_NAME=""
        )
        ET.SubElement(tool, "PACKAGE", NAME="Ghidra Core")

    before = ET.tostring(root)
    utility = ensure(tool, "PACKAGE", NAME="Utility")
    for exclusion in utility.findall(f"EXCLUDE[@CLASS='{PLUGIN}']"):
        utility.remove(exclusion)
    ensure(utility, "INCLUDE", CLASS=PLUGIN)

    # With both transports off, GhidraMCP falls back to TCP.
    options = ensure(tool, "OPTIONS")
    category = ensure(options, "CATEGORY", NAME="GhidraMCP HTTP Server")
    for transport, value in (("UDS", "true"), ("TCP", "false")):
        state = ensure(category, "STATE", NAME=f"Enable {transport} Transport")
        state.set("TYPE", "boolean")
        state.set("VALUE", value)

    if ET.tostring(root) == before:
        return

    path.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=path.parent) as directory:
        staged = Path(directory) / path.name
        ET.ElementTree(root).write(staged, encoding="utf-8", xml_declaration=True)
        staged.chmod(0o600)
        staged.replace(path)


if __name__ == "__main__":
    configure(Path(sys.argv[1]), sys.argv[2])
