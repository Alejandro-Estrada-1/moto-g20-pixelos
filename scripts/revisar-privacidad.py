#!/usr/bin/env python3
"""Busca datos personales en lo que se va a publicar y falla si encuentra algo.

  revisar-privacidad.py              revisa los archivos que git subiria
  revisar-privacidad.py archivo...   revisa esos archivos, tambien imagenes: abre lo que
                                     venga comprimido con gzip o xz (ramdisk, encabezados)

Tus propios patrones (serie, IMEI, telefono...) van en .git/patrones-privados, uno por
linea. Ese archivo nunca se sube.
"""
import lzma
import pathlib
import re
import subprocess
import sys
import zlib

RAIZ = pathlib.Path(__file__).resolve().parent.parent
PATRONES = [
    rb"QAAAA[A-Za-z0-9+/]{100}",          # llave ADB
    rb"BEGIN [A-Z ]*PRIVATE KEY-----\n",  # llave privada
    rb"gh[pousr]_[A-Za-z0-9]{30}",        # token de GitHub
]
privados = RAIZ / ".git/patrones-privados"
if privados.exists():
    PATRONES += [x for x in privados.read_bytes().split(b"\n") if x.strip()]
ER = re.compile(b"|".join(b"(?:" + p + b")" for p in PATRONES))
GRANDE = 256 << 20


def capas(d):
    yield "", d
    for m in re.finditer(rb"\x1f\x8b\x08|\xfd7zXZ\0", d):
        try:
            x = zlib.decompressobj(31) if d[m.start()] == 0x1F else lzma.LZMADecompressor()
            o = x.decompress(d[m.start():], GRANDE)
        except (zlib.error, lzma.LZMAError):
            continue
        if len(o) > 512:
            yield f" (comprimido en {m.start():#x})", o


if len(sys.argv) > 1:
    lista = [pathlib.Path(x) for x in sys.argv[1:]]
else:
    s = subprocess.run(["git", "ls-files", "-z", "--cached", "--others", "--exclude-standard"], cwd=RAIZ, capture_output=True, check=True)
    lista = [RAIZ / x.decode() for x in s.stdout.split(b"\0") if x]
mal = 0
for f in lista:
    if f.resolve() == pathlib.Path(__file__).resolve() or not f.is_file():
        continue
    for donde, datos in capas(f.read_bytes()):
        h = ER.findall(datos)
        if h:
            mal = 1
            print(f"DATO PERSONAL en {f}{donde}: {len(h)} coincidencia(s), p. ej. {h[0][:8]!r}...")
print("Revisados", len(lista), "archivos:", "HAY DATOS PERSONALES" if mal else "sin datos personales")
sys.exit(mal)
