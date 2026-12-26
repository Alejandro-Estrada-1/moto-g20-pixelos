#!/usr/bin/env python3
"""generar.py salida.h url_ota [llave_adb.pub]: mete java-g20.rc y java-g20.sh en el shim."""
import pathlib
import sys

aqui = pathlib.Path(__file__).resolve().parent


def c(nombre, texto):
    lineas = texto.splitlines(keepends=True)
    esc = [x.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n").replace("?", "\\?") for x in lineas]
    return f"static const char {nombre}[] =\n" + "\n".join(f'    "{x}"' for x in esc) + ";\n"


rc = (aqui / "java-g20.rc").read_text().replace("@OTA_URL@", sys.argv[2]).replace("@SCRIPT@", "/dev/.java-g20.sh")
sal = ""
if len(sys.argv) > 3 and sys.argv[3]:
    rc += (aqui / "adb-propio.rc").read_text()
    llave = pathlib.Path(sys.argv[3]).read_text().split()[0]
    sal += "#define CON_ADB 1\n" + c("ADB_PUBKEY", llave + "\n")
sal += c("RC_APPEND", rc) + c("SCRIPT", (aqui / "java-g20.sh").read_text())
pathlib.Path(sys.argv[1]).write_text(sal)
