# Ejercicio 010 — Manejo de Errores: set -u, pipefail y Exit Codes

**Nivel:** Avanzado  
**Script:** `safe_recon.sh`

---

## Enunciado

Reescribir el script de enumeración del sistema con control real de errores: validación de dependencias, manejo explícito de exit codes, funciones con `return`, y un resumen del estado de ejecución. El objetivo es construir un script que falle de forma predecible y controlada.

---

## Teoría

### El problema: Bash falla silenciosamente por defecto

Por defecto, un script Bash continúa ejecutándose aunque un comando falle:

```bash
#!/bin/bash
cat /archivo/que/no/existe    # Error — pero el script continúa
echo "Esto se ejecuta igual"  # ← Se ejecuta aunque hubo un error arriba
```

En un script de pentesting, esto es peligroso:
- Puede mostrar resultados vacíos o incorrectos como si fueran válidos
- Puede tomar decisiones basadas en datos inexistentes
- Hace el debugging extremadamente difícil

---

### `set` — configurar el comportamiento del shell

`set` modifica opciones del shell. Las más importantes para scripting robusto:

#### `set -e` (errexit)

```bash
set -e
```

El script termina inmediatamente si cualquier comando devuelve un exit code distinto de cero.

**Problema con `-e`:** Rompe el flujo cuando usas exit codes para control de lógica:

```bash
set -e
grep "patrón" archivo   # Si no hay match, grep devuelve 1 → el script termina
# ¡Pero quizás querías manejar el "no match" tú mismo!
```

Por esto, este ejercicio **no usa `set -e`** y prefiere el control manual de exit codes.

#### `set -u` (nounset)

```bash
set -u
```

Tratar variables no definidas como error. Sin `-u`:

```bash
echo $variable_inexistente   # Imprime string vacío — bug silencioso
```

Con `-u`:

```bash
set -u
echo $variable_inexistente   # Error: unbound variable — script termina
```

Esto previene bugs donde olvidas inicializar una variable o escribes mal su nombre.

**Excepciones:** Para verificar si una variable existe sin que `-u` falle:

```bash
echo "${variable:-valor_default}"   # Si no existe, usa el default
[[ -n "${variable+x}" ]]            # Prueba si está definida sin acceder al valor
```

#### `set -o pipefail`

```bash
set -o pipefail
```

Por defecto, el exit code de un pipeline (`cmd1 | cmd2 | cmd3`) es el exit code del **último** comando, ignorando errores en los comandos anteriores:

```bash
# Sin pipefail:
cat /no/existe | grep "algo" | wc -l
echo $?   # 0 — wc salió bien aunque cat falló

# Con pipefail:
set -o pipefail
cat /no/existe | grep "algo" | wc -l
echo $?   # 1 — el error de cat se propaga
```

Con `pipefail`, el exit code del pipeline es el del **primer comando que falle** (el más a la izquierda que devuelva código != 0).

#### Combinación recomendada

```bash
set -uo pipefail
# -u: variables no definidas son error
# -o pipefail: errores en pipes se propagan
# No usamos -e porque queremos control manual de exit codes
```

---

### Exit codes — el protocolo de comunicación entre procesos

El **exit code** (código de salida) es un entero que un proceso devuelve a su proceso padre cuando termina. Es el mecanismo principal para comunicar éxito o fallo.

Convenciones:

| Exit code | Significado                                     |
|-----------|-------------------------------------------------|
| `0`       | Éxito                                           |
| `1`       | Error genérico                                  |
| `2`       | Uso incorrecto del comando / argumento inválido |
| `126`     | Archivo no ejecutable                           |
| `127`     | Comando no encontrado                           |
| `128+N`   | Terminado por señal N (ej: 130 = Ctrl+C = SIGINT 2) |
| `255`     | Exit code fuera de rango (wrap-around)          |

En Bash, el exit code del último comando está en `$?`:

```bash
ls /ruta/existente
echo $?   # 0

ls /ruta/que/no/existe
echo $?   # 2
```

---

### Funciones con `return` — exit codes de funciones

Las funciones en Bash también devuelven exit codes. Por defecto, el exit code de una función es el exit code del último comando ejecutado en ella.

```bash
function check_file(){
    [[ -f "$1" ]] && return 0 || return 1
    # return 0: la función indica éxito
    # return 1: la función indica fallo
}

if check_file "/etc/passwd"; then
    echo "Existe"
fi
```

**`return` vs `exit`:**
- `return N`: termina la función y devuelve N al llamador
- `exit N`: termina el **script completo** (o el subshell actual)

Nunca usar `exit` dentro de una función que puede ser llamada en un contexto donde no quieres terminar el script entero.

---

### `command -v` — verificar disponibilidad de herramientas

```bash
if ! command -v nmap &>/dev/null; then
    echo "nmap no está instalado"
fi
```

`command -v nombre` busca `nombre` en:
1. Funciones definidas en el shell
2. Aliases
3. Builtins de Bash
4. El `$PATH`

Devuelve 0 si lo encuentra, 1 si no. Con `-v`, imprime la ruta. La redirección `&>/dev/null` suprime el output — solo nos interesa el exit code.

Es preferible a `which` porque `which` solo busca en `$PATH` y puede no estar disponible en todos los sistemas.

---

### Wrapper de funciones — el patrón `run_task`

```bash
function run_task(){
    local func_name=$1
    
    $func_name > /dev/null 2>&1   # Ejecutar silenciosamente
    local status=$?                # Capturar exit code
    
    if [ $status -eq 0 ]; then
        $func_name                 # Re-ejecutar para mostrar output
        echo -e "${greenColour}[+] $func_name → OK${endColour}"
        ((ok_tasks++))
    else
        echo -e "${redColour}[!] $func_name → FAILED (exit: $status)${endColour}"
        ((fail_tasks++))
    fi
}
```

Este patrón ejecuta la función dos veces cuando tiene éxito (una para verificar, una para mostrar), lo cual no es ideal en producción. Una mejora:

```bash
function run_task(){
    local func_name=$1
    local output
    local status
    
    output=$($func_name 2>&1)   # Capturar todo el output
    status=$?
    
    if [ $status -eq 0 ]; then
        echo "$output"
        echo -e "${greenColour}[+] $func_name → OK${endColour}"
        ((ok_tasks++))
    else
        echo -e "${redColour}[!] $func_name → FAILED (exit: $status)${endColour}"
        ((fail_tasks++))
    fi
}
```

---

### `mapfile` con manejo de errores

```bash
mapfile -t usuarios_validos < <(grep "sh$" /etc/passwd | cut -d':' -f1)
```

Con `set -o pipefail`, si `grep` falla (por ejemplo, `/etc/passwd` no existe), el error se propaga. Sin `pipefail`, `mapfile` recibiría un array vacío sin indicación de error.

Para manejar el caso de array vacío después del mapfile:

```bash
if [[ ${#usuarios_validos[@]} -eq 0 ]]; then
    echo "No se encontraron usuarios válidos"
    return 1
fi
```

---

### Contadores de estado — declaración correcta

```bash
declare -i ok_tasks=0
declare -i fail_tasks=0
```

`declare -i` declara variables como enteros. Esto significa:
- Cualquier asignación se convierte automáticamente a entero
- `((ok_tasks++))` funciona sin necesidad de sintaxis especial

---

### Modo verbose con `set -x`

```bash
set -x   # Activa el modo debug
# Bash imprime cada comando antes de ejecutarlo con el prefijo "+"
set +x   # Desactiva el modo debug
```

Ejemplo de output con `set -x`:

```
+ kernelInfo
+ echo -ne '\nSISTEMA: GNU/Linux'
SISTEMA: GNU/Linux
+ uname -r
6.8.0-kali3-amd64
```

Muy útil para debugging de scripts complejos — puedes ver exactamente qué se ejecuta y en qué orden.

---

## El script explicado

```bash
#!/usr/bin/env bash

# --- CONFIGURACIÓN DE SEGURIDAD ---
set -uo pipefail
# -u: error si usas variable no definida
# -o pipefail: errores en pipes se propagan

declare -i ok_tasks=0
declare -i fail_tasks=0

# Variables con manejo de errores:
source /etc/os-release 2>/dev/null || true
# || true: si source falla, el script no termina (importante con set -u)
# 2>/dev/null: silencia errores de source

sistema=$(uname -o)
# Si uname falla, con set -u el script terminará → comportamiento correcto

# mapfile con manejo de posible vacío:
mapfile -t usuarios_validos < <(grep "sh$" /etc/passwd | cut -d':' -f1)
mapfile -t puertos < <(ss -tulnp | awk '{split($5,a,":"); print a[length(a)]}' | sed -n '2,$p' | uniq -u)

trap ctrl_c INT
trap 'tput cnorm' EXIT
# trap EXIT garantiza que el cursor vuelve incluso si hay un error no capturado

function checkDependencies(){
    local deps=("ss" "awk" "grep" "ps" "uname")
    for dep in "${deps[@]}"; do
        if ! command -v "${dep}" &>/dev/null; then
            echo -e "${redColour}[!] Dependencia faltante: $dep${endColour}"
            return 1   # return 1: fallo, pero no termina el script
        fi
    done
    return 0   # return 0: todas las dependencias presentes
}

function kernelInfo(){
    echo -ne "${yellowColour}SISTEMA${endColour}${grayColour}:${endColour} ${sistema}"
    echo -ne " | ${yellowColour}KERNEL${endColour}${grayColour}:${endColour} ${kernel_version}\n"
    [[ -n "$sistema" ]] && return 0 || return 1
    # -n: no vacío → devuelve 0 (éxito) si la variable tiene contenido
}

function validUsers(){
    echo -e "${yellowColour}USUARIOS VALIDOS${endColour}${grayColour}:${endColour} ${usuarios_validos[*]}"
    [[ ${#usuarios_validos[@]} -gt 0 ]] && return 0 || return 1
    # ${#array[@]}: número de elementos
    # -gt 0: mayor que cero → hay al menos un usuario
}

function run_task(){
    local func_name=$1
    
    $func_name > /dev/null 2>&1   # Primera ejecución: solo verificar exit code
    local status=$?
    
    if [ $status -eq 0 ]; then
        $func_name   # Segunda ejecución: mostrar output real
        echo -e "${greenColour}[+] $func_name\t → OK${endColour}"
        ((ok_tasks++))
    else
        echo -e "${redColour}[!] $func_name\t → FAILED (exit: $status)${endColour}"
        ((fail_tasks++))
    fi
}

function GetSystemInfo(){
    tput civis
    echo -e "${blueColour}\n[*] INICIANDO SAFE RECON...${endColour}\n"
    
    if checkDependencies; then
        echo -e "${greenColour}[+] Dependencias → OK${endColour}\n"
        
        run_task "kernelInfo"
        run_task "distroInfo"
        run_task "userInfo"
        run_task "validUsers"
        run_task "openPorts"
    else
        echo -e "${redColour}[!] Error: Dependencias faltantes.${endColour}"
        return 1
    fi

    # RESUMEN FINAL:
    echo -e "\n${grayColour}----------------------------------------${endColour}"
    echo -e "${greenColour}FUNCIONES OK: $ok_tasks${endColour}"
    echo -e "${redColour}FUNCIONES FAILED: $fail_tasks${endColour}"
    echo -e "${grayColour}----------------------------------------${endColour}"
}

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    declare -i parameter_counter=0
    
    while getopts "evh" args; do
        case $args in
            e) GetSystemInfo; ((parameter_counter++)) ;;
            v) set -x; ((parameter_counter++)) ;;
            # set -x activa modo debug — cada comando se imprime antes de ejecutarse
            h) helpPanel; exit 0 ;;
            *) helpPanel; exit 1 ;;
        esac
    done

    if [[ $parameter_counter -eq 0 ]]; then
        helpPanel
    fi
fi
```

---

## Resultado esperado

```
[*] INICIANDO SAFE RECON...

[+] Dependencias → OK

SISTEMA: GNU/Linux | KERNEL: 6.8.0-kali3-amd64
[+] kernelInfo     → OK
DISTRIBUCION: kali
[+] distroInfo     → OK
USER: kali | GRUPOS: kali,sudo,cdrom
[+] userInfo       → OK
USUARIOS VALIDOS: root kali
[+] validUsers     → OK
PUERTOS: 22 80 443
[+] openPorts      → OK

----------------------------------------
FUNCIONES OK: 5
FUNCIONES FAILED: 0
----------------------------------------
```

---

## Notas técnicas

- `set -e` no se usa aquí deliberadamente — rompe el flujo cuando los exit codes se usan para lógica
- `set -u` puede romper scripts que asumen variables vacías son válidas — revisar todos los `$VAR` sin inicializar
- `|| true` es el patrón para "ejecutar y no fallar aunque haya error" cuando `pipefail` está activo
- `command -v` es preferible a `which` para verificar disponibilidad de comandos
- El doble `$func_name` en `run_task` es ineficiente — en producción capturar output en variable y luego imprimirlo
- `declare -i` hace que `((counter++))` sea equivalente a `counter=$((counter + 1))`
