#!/usr/bin/env python3
"""anonimizar_kernel.py Image salida: quita usuario@equipo de donde se compilo el kernel.

Aparece en linux_banner y otra vez dentro de kheaders.tar.xz (CONFIG_IKHEADERS). No cambia
ningun tamano ni desplazamiento: el tar se vuelve a comprimir y se rellena con ceros, que
el formato xz permite. Si compilas con KBUILD_BUILD_USER/HOST propios no hace falta.
"""
import lzma
import re
import sys


def limpiar(b):
    def r(m):
        n = len(m.group(1)) + len(m.group(3))
        return (b"java" + m.group(2) + b"java17" + b"-" * n)[:len(m.group(0))]
    # banner: "(usuario@equipo) ("
    b = re.sub(rb"(?<=\()([\w.-]+)(@)([\w.-]+)(?=\) \()", lambda m: (b"java@java17" + b"-" * 80)[:len(m.group(0))], b)
    for k in (b"LINUX_COMPILE_BY", b"LINUX_COMPILE_HOST"):
        b = re.sub(rb'(?<=#define ' + k + rb' ")[^"]*(?=")', lambda m: (b"java17" + b"-" * 80)[:len(m.group(0))], b)
    return b


d = open(sys.argv[1], "rb").read()
sal = bytearray(limpiar(d))
i = d.find(b"\xfd7zXZ\0")
if i >= 0:
    x = lzma.LZMADecompressor()
    tar = x.decompress(d[i:])
    tam = len(d) - len(x.unused_data) - i
    nuevo = lzma.compress(limpiar(tar), check=lzma.CHECK_CRC32, preset=9 | lzma.PRESET_EXTREME)
    if len(nuevo) > tam:
        sys.exit(f"ALTO: los encabezados comprimidos crecieron {len(nuevo) - tam} bytes")
    sal[i:i + tam] = nuevo + b"\0" * (tam - len(nuevo))
assert len(sal) == len(d)
open(sys.argv[2], "wb").write(sal)
print("OK: kernel sin nombre de equipo")
