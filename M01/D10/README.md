# EJERCICIO #010 — SCRIPT: safe_recon.sh

## Concepto: manejo de errores en Bash

En Bash, por defecto, los scripts continúan ejecutándose incluso si ocurren errores.

Este ejercicio introduce control real de ejecución usando:

- `set -u` → error si una variable no existe
- `set -o pipefail` → detecta errores dentro de pipes
- manejo manual de exit codes (`$?`)
- funciones con `return`
- control de flujo seguro

En pentesting esto es crítico para:
- evitar resultados falsos
- detectar fallos en herramientas
- construir scripts confiables

---

## Objetivo

Reescribir un script de enumeración para que:

- maneje errores correctamente
- valide dependencias
- controle ejecución por función
- genere un resumen de estado

---

## Script

```bash
safe_recon.sh
Flags
-e → ejecutar enumeración completa
-v → modo verbose/debug (set -x)
-h → ayuda
Configuración de seguridad
set -uo pipefail
-u → evita uso de variables no definidas
pipefail → detecta errores en pipelines

No se usa set -e porque:

rompería el flujo del script
las funciones usan return para control manual
Funcionalidad
Validación de dependencias
command -v <binario>

Se validan:

ss
awk
grep
ps
uname

Si falta alguna, el script falla controladamente.

Funciones con control de estado

Cada función:

retorna 0 si todo está bien
retorna 1 si falla

Ejemplo:

[[ -n "$user" ]] && return 0 || return 1
Ejecución controlada (wrapper)
run_task "funcion"

Este wrapper:

ejecuta la función en silencio
captura exit code ($?)
imprime resultado
incrementa contadores

Output:

[+] kernelInfo     → OK
[!] userInfo       → FAILED (exit: 1)
Enumeración del sistema

Incluye:

kernel y sistema (uname)
distribución (/etc/os-release)
usuario actual y grupos
usuarios válidos (/etc/passwd)
puertos abiertos (ss)
Uso de arrays
mapfile -t usuarios_validos < <(grep "sh$" /etc/passwd)
captura datos en arrays
permite validación posterior
Resumen final
FUNCIONES OK: X
FUNCIONES FAILED: Y

Permite ver rápidamente el estado general del script.

Uso
chmod +x safe_recon.sh

./safe_recon.sh -e
./safe_recon.sh -v -e
./safe_recon.sh -h
Output esperado
[*] INICIANDO SAFE RECON...

[+] kernelInfo     → OK
[+] distroInfo     → OK
[!] userInfo       → FAILED (exit: 1)
[+] validUsers     → OK
[+] openPorts      → OK

----------------------------------------
FUNCIONES OK: 4
FUNCIONES FAILED: 1
----------------------------------------
Conceptos aplicados
manejo de errores en Bash
set -u y pipefail
control manual de exit codes
funciones con return
uso de arrays (mapfile)
validación de dependencias
parsing de sistema (uname, ss, /etc/passwd)
getopts
manejo de señales con trap
