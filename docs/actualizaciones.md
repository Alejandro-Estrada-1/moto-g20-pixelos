# Cómo funcionan las actualizaciones

La GSI trae el mecanismo de TrebleDroid, que no usa las ranuras A/B ni toca `super`:

1. La app Treble lee [`ota/ota.json`](../ota/ota.json). La dirección se la da el shim en `ro.system.ota.json_url`.
2. Si la fecha es mayor que la del sistema instalado, `phh-ota` reserva 4 GiB en `/data/gsi/phh` y la app descomprime ahí la descarga.
3. `phh-ota switch-slot` anota en `/metadata/phh/img` qué copia usar.
4. En el siguiente arranque, el `init` del sistema base ve la nota, monta esa copia como raíz y se vuelve a ejecutar desde ella.

El sistema base queda intacto en `system_b`: es a donde se regresa si algo falla.

## Lo que agrega este proyecto

**Los arreglos van dentro de cada actualización.** Las reglas que el shim monta sobre el sistema base se pierden en el paso 4: `init` mueve los montajes comparando solo el principio del nombre, cree que `/system/...` está dentro de `/sys` y lo omite. Por eso `construir-ota.sh` guarda las reglas en la imagen, y así también pueden mejorar sin volver a BROM. Una GSI sin pasar por ese script arrancaría sin pantalla ni cámara.

**Bluetooth va con cada sistema.** La biblioteca corregida tiene que ser de la misma compilación. `construir-ota.sh` la saca de la GSI nueva, localiza la llamada por sus símbolos y la guarda en `/system/etc/java-g20/`. Si el sistema no trae una que le corresponda, se usa la original.

**Regreso automático.** El shim cuenta en `/metadata/phh/intentos` los arranques de una actualización que nunca terminó de iniciar:

| Archivo en `/metadata/phh/` | Contenido |
|---|---|
| `img` | copia que se va a arrancar, `a` o `b` |
| `ok` | última copia que arrancó completa |
| `intentos` | arranques seguidos sin terminar |

Después de 3 intentos vuelve a la copia de `ok` o, si no hay, al sistema base. Una actualización que ya arrancó bien una vez no se vuelve a contar.

## Qué se comprobó

En QEMU, con el kernel, el ramdisk y las particiones del teléfono (en `vendor` se cambiaron por versiones de software las llaves, el gatekeeper y el control de ranuras, y se quitó lo que depende de hardware ausente):

| Prueba | Resultado |
|---|---|
| `phh-ota` reserva 4 GiB en `/data` cifrado con este kernel | Correcto |
| Lo escrito coincide con la imagen original | Correcto, por muestras al inicio y al final |
| Arranca desde la copia nueva con SELinux Enforcing | Correcto, hasta iniciar Zygote |
| GPU y Bluetooth corregidos dentro del sistema nuevo | Correcto |
| Una actualización confirmada sigue en uso y no se vuelve a contar | Correcto |
| Una que no termina de arrancar 3 veces regresa sola al sistema base | Correcto, al cuarto arranque |
| Quitarla a mano no toca las llaves de cifrado | Correcto, sobre una copia de prueba de `metadata` |

El emulador no tiene pantalla, así que ahí Android no llega al escritorio. La confirmación del arranque se ejecutó a mano.

> [!NOTE]
> **Falta comprobar en el teléfono:** la descarga desde la app, que el escritorio cargue desde la copia nueva y cuánto tarda.

## Publicar una actualización

`.github/workflows/vigilar-gsi.yml` revisa cada día si Doze-off publicó una GSI. Si la hay, corre `construir-ota.sh`, deja una versión preliminar y abre un aviso. Los teléfonos no la ven todavía.

Después de probarla, se ofrece a todos con el proceso **Ofrecer OTA** (`ofrecer-ota.yml`), que copia su `ota.json` a `ota/`.

`construir-ota.sh` se detiene si la GSI no es Android 17, no trae `phh-ota`, no trae VNDK 30, no cabe en 4 GiB o si el parche de Bluetooth ya no corresponde.

A mano: `./scripts/construir-ota.sh GSI.img.xz 20270105-r1`
