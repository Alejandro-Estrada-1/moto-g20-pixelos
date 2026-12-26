#!/usr/bin/env python3
"""Quita la llamada a bluetooth::shim::ACL_Flush de L2CA_FlushChannel en libbluetooth_jni.so.

Despues de HCI Enhanced_Flush (0x0c5f) al controlador Marlin3 se le queda un paquete ACL
atrasado: START/SUSPEND de AVDTP no salen hasta el siguiente envio, pasan 15 s sin
respuesta y se cae el audio A2DP.

Los simbolos salen de .gnu_debugdata, asi que sirve para cualquier compilacion. Si no hay
exactamente una llamada, se detiene sin escribir nada.
"""
import lzma
import struct
import sys

FLUSH = b"_ZN9bluetooth4shim9ACL_FlushEt"
CANAL = b"_Z17L2CA_FlushChanneltt"
NOP = 0xD503201F


def secciones(elf):
    assert elf[:5] == b"\x7fELF\x02", "no es un ELF de 64 bits"
    shoff, = struct.unpack_from("<Q", elf, 0x28)
    tam, num, idx = struct.unpack_from("<HHH", elf, 0x3A)
    s = [struct.unpack_from("<IIQQQQIIQQ", elf, shoff + i * tam) for i in range(num)]
    base = s[idx][4]
    return {elf[base + x[0]:elf.index(b"\0", base + x[0])].decode(): x for x in s}


def simbolos(elf):
    sec = secciones(elf)
    tab, cad = sec[".symtab"], sec[".strtab"]
    res = {}
    for off in range(tab[4], tab[4] + tab[5], 24):
        nom, _, _, _, val, tam = struct.unpack_from("<IBBHQQ", elf, off)
        ini = cad[4] + nom
        res[elf[ini:elf.index(b"\0", ini)]] = (val, tam)
    return res


def main():
    if len(sys.argv) != 3:
        sys.exit(f"uso: {sys.argv[0]} original.so parcheada.so")
    d = bytearray(open(sys.argv[1], "rb").read())
    dbg = secciones(d).get(".gnu_debugdata")
    if not dbg:
        sys.exit("ALTO: la biblioteca no trae .gnu_debugdata")
    sim = simbolos(lzma.decompress(bytes(d[dbg[4]:dbg[4] + dbg[5]])))
    if FLUSH not in sim or CANAL not in sim:
        sys.exit("ALTO: no estan los simbolos de Bluetooth esperados")
    destino, (ini, tam) = sim[FLUSH][0], sim[CANAL]

    # direccion virtual -> posicion en el archivo
    phoff, = struct.unpack_from("<Q", d, 0x20)
    ptam, pnum = struct.unpack_from("<HH", d, 0x36)
    delta = None
    for i in range(pnum):
        tipo, _, off, va, _, fs = struct.unpack_from("<IIQQQQ", d, phoff + i * ptam)
        if tipo == 1 and va <= ini < va + fs:
            delta = off - va
    if delta is None:
        sys.exit("ALTO: la funcion no esta en ningun segmento")

    hallados = []
    for va in range(ini, ini + tam, 4):
        w, = struct.unpack_from("<I", d, va + delta)
        if w >> 26 == 0x25:
            salto = w & 0x3FFFFFF
            salto -= (salto >> 25) << 26
            if va + salto * 4 == destino:
                hallados.append(va + delta)
    if len(hallados) != 1:
        sys.exit(f"ALTO: se esperaba 1 llamada a ACL_Flush y hay {len(hallados)}")
    struct.pack_into("<I", d, hallados[0], NOP)
    open(sys.argv[2], "wb").write(d)
    print(f"OK: llamada a ACL_Flush anulada en {hallados[0]:#x}")


if __name__ == "__main__":
    main()
