#!/usr/bin/env python3
"""generate.py output.h ota_url [adb_key.pub]: embeds java-g20.rc and java-g20.sh into the shim."""
import pathlib
import sys

here = pathlib.Path(__file__).resolve().parent


def c(name, text):
    lines = text.splitlines(keepends=True)
    esc = [x.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n").replace("?", "\\?") for x in lines]
    return f"static const char {name}[] =\n" + "\n".join(f'    "{x}"' for x in esc) + ";\n"


rc = (here / "java-g20.rc").read_text().replace("@OTA_URL@", sys.argv[2]).replace("@SCRIPT@", "/dev/.java-g20.sh")
out = ""
if len(sys.argv) > 3 and sys.argv[3]:
    rc += (here / "personal-adb.rc").read_text()
    key = pathlib.Path(sys.argv[3]).read_text().split()[0]
    out += "#define WITH_ADB 1\n" + c("ADB_PUBKEY", key + "\n")
out += c("RC_APPEND", rc) + c("SCRIPT", (here / "java-g20.sh").read_text())
pathlib.Path(sys.argv[1]).write_text(out)
