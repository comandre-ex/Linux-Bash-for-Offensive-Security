# Ejercicio 007 — Redirecciones, File Descriptors y Logging

**Nivel:** Intermedio — Avanzado  
**Script:** `recon_log.sh`

---

## Enunciado

Crear una herramienta que ejecute tareas de reconocimiento (ping, port scan, comandos arbitrarios) y registre toda la actividad en archivos de log estructurados, diferenciando stdout de stderr y usando `tee` para output dual.

---

## Teoría

### File Descriptors — qué son y cómo funcionan

Un **file descriptor** (FD) es un número entero que el kernel asigna a cada recurso de I/O abierto por un proceso. Es la abstracción fundamental de I/O en UNIX: todo es un archivo, todo es un FD.

Cuando un proceso arranca, hereda tres FDs abiertos:

| FD | Nombre  | Descripción                              |
|----|---------|------------------------------------------|
| 0  | stdin   | Entrada estándar (teclado por defecto)   |
| 1  | stdout  | Salida estándar (terminal por defecto)   |
| 2  | stderr  | Salida de errores (terminal por defecto) |

Internamente, el kernel mantiene una **tabla de file descriptors** por proceso. Cada entrada apunta a un archivo abierto en el sistema de archivos del kernel (VFS). Cuando redireccionas, no cambias el archivo — cambias a qué archivo apunta ese número de FD.

Puedes ver los FDs de un proceso en `/proc/PID/fd/`.

---

### Redirecciones — tabla completa

```bash
>  archivo      # stdout → archivo (sobrescribe)
>> archivo      # stdout → archivo (append)
2> archivo      # stderr → archivo (sobrescribe)
2>> archivo     # stderr → archivo (append)
&> archivo      # stdout + stderr → archivo (sobrescribe)
&>> archivo     # stdout + stderr → archivo (append)
2>&1            # stderr → donde apunte stdout (actualmente)
1>&2            # stdout → donde apunte stderr
< archivo       # archivo → stdin
<< EOF ... EOF  # here-document → stdin
<<< "string"    # here-string → stdin
```

**El orden de las redirecciones importa:**

```bash
# stderr va a archivo, stdout sigue en terminal:
comando > /dev/null 2>&1
# ¿Qué hace?
# 1. > /dev/null → stdout ahora apunta a /dev/null
# 2. 2>&1        → stderr ahora apunta a donde stdout apunta (=/dev/null)
# Resultado: ambos van a /dev/null

# TRAMPA — orden incorrecto:
comando 2>&1 > /dev/null
# 1. 2>&1       → stderr apunta a donde stdout apunta (=terminal)
# 2. > /dev/null → stdout ahora apunta a /dev/null
# Resultado: stderr sigue en terminal, solo stdout va a /dev/null
```

La regla: las redirecciones se procesan **de izquierda a derecha**.

---

### `/dev/null` — el agujero negro del sistema

`/dev/null` es un **device file** especial del kernel:
- Cualquier cosa que escribas en él se descarta inmediatamente
- Leer de él devuelve EOF inmediatamente

Es el lugar correcto para descartar output que no te interesa. Muy usado en enumeración para silenciar errores:

```bash
nmap -sV $target 2>/dev/null
ping -c1 $host 2>/dev/null
nc -zv $host $port 2>/dev/null
```

---

### `tee` — duplicar el output

```bash
comando | tee archivo.txt
```

`tee` lee de stdin y escribe simultáneamente en stdout Y en el archivo especificado. Permite ver el output en tiempo real Y guardarlo en disco.

```bash
# Modo append:
comando | tee -a archivo.txt

# Múltiples archivos:
comando | tee archivo1.txt archivo2.txt
```

Internamente, `tee` hace:
1. Lee un buffer de stdin
2. Escribe ese buffer en stdout (FD 1)
3. Escribe ese buffer en el(los) archivo(s)
4. Repite hasta EOF

---

### Captura de stdout y stderr por separado

```bash
stdout=$(comando 2>/dev/null)
```

Este patrón captura solo stdout. Stderr va a `/dev/null`.

Para capturar ambos:

```bash
stdout=$(comando 2>/tmp/err_file)
stderr=$(cat /tmp/err_file)
rm -f /tmp/err_file
```

El script usa exactamente este patrón en `executeCommand()`. Una alternativa más elegante:

```bash
{ stdout=$( { comando; } 2>&3 ); } 3>&1
# Complejo pero correcto — captura stdout en variable, stderr sigue en terminal
```

---

### `eval` — ejecución dinámica de comandos

```bash
eval "${cmd}"
```

`eval` toma un string y lo **re-evalúa como código Bash**. Permite construir comandos dinámicamente.

**Peligro de seguridad:** si `$cmd` viene de input del usuario sin sanitizar, un atacante puede inyectar comandos:

```bash
cmd="ls; rm -rf /"   # ¡Desastroso si se evalúa!
eval "$cmd"
```

En este script es aceptable porque la herramienta la usa el pentester para ejecutar sus propios comandos. En scripts que procesan input externo no confiable, nunca usar `eval`.

Alternativa segura cuando el comando es conocido:

```bash
# En vez de eval:
"$cmd" "$@"
# O para ejecutar desde string:
bash -c "$cmd"
```

---

### Process substitution avanzada con `> >()`

```bash
eval "$cmd" > >(tee -a "$LOG_DIR/output.txt") 2>>"$LOG_DIR/errors.txt"
```

`>(comando)` es **process substitution de salida**: crea un pipe donde el proceso padre escribe y `comando` lee. El kernel asigna un FD temporal.

Diferencia de `| tee`:
- `cmd | tee file`: `cmd` y `tee` corren en subshells, el scope de variables puede perderse
- `cmd > >(tee file)`: `cmd` corre en el shell actual, `tee` en el subshell de substitución

---

### Logging estructurado — diseño

Un buen sistema de logs tiene:

1. **Separación de stdout/stderr** — los errores en su propio archivo, el output limpio en otro
2. **Timestamps** — para correlación temporal de eventos
3. **Contexto** — qué comando generó ese output
4. **Numeración** — para referenciar entradas específicas

El script implementa esto con:

```bash
declare -r route_file_ping_logs="${directory}/ping_logs.log"
declare -r route_file_port_logs="${directory}/port_logs.log"
declare -r route_file_output_logs="${directory}/output.txt"
declare -r route_file_error_logs="${directory}/errors.txt"
```

Cada tipo de actividad tiene su archivo. La función `getLogNumber()` mantiene un contador de entradas por archivo.

---

## El script explicado

```bash
# --- Directory Logs ---
declare -r directory="/tmp/logs"
# /tmp es volátil — se limpia al reiniciar. Perfecto para logs de sesión.
# Para persistencia real, usar $HOME/.local/share/herramienta/

function ensureDirectory(){
    [[ ! -d "${directory}" ]] && mkdir -p "${directory}" 2>/dev/null
    # mkdir -p: crea el directorio y todos los padres necesarios
    # 2>/dev/null: silencia errores si ya existe (aunque [[ ! -d ]] los previene)
}

function getLogNumber(){
    local file="${1}"
    [[ ! -f "${file}" ]] && echo 1 && return
    # Si el archivo no existe, el primer log será el #1
    
    local count
    count=$(grep -c "^========== LOG" "${file}")
    # grep -c: cuenta líneas que coincidan con el patrón
    # ^=========: el ^ ancla al inicio de línea
    echo $((count + 1))
    # El próximo número es el actual + 1
}

function validateIP(){
    local ip="${1}"
    local regex="^([0-9]{1,3}\.){3}[0-9]{1,3}$"
    
    [[ "${ip}" =~ ${regex} ]] || return 1
    # || return 1: si el regex no coincide, devuelve código de error inmediatamente
    
    IFS='.' read -r o1 o2 o3 o4 <<< "${ip}"
    # Divide la IP en sus 4 octetos
    
    for octet in $o1 $o2 $o3 $o4; do
        ((octet >= 0 && octet <= 255)) || return 1
        # Valida rango de cada octeto con aritmética
    done
    return 0
}

function pingLog(){
    local target_ip="${1}"
    ensureDirectory
    
    if ! validateIP "${target_ip}"; then
        echo -e "${redColour}[!] IP inválida:${endColour} ${target_ip}"
        return 1
    fi
    
    local output
    output=$(ping -c1 "${target_ip}" 2>/dev/null)
    # ping -c1: solo un ping
    # 2>/dev/null: stderr descartado — errores de red no nos interesan en stdout
    
    local log_number
    log_number=$(getLogNumber "${route_file_ping_logs}")
    
    if [[ -z "${output}" ]]; then
        # -z: verdadero si el string está vacío
        echo -e "${redColour}[!] Host no responde${endColour}"
    else
        # Extraer TTL y tiempo de respuesta del output de ping
        local ttl time
        ttl=$(echo "${output}" | grep -oP "ttl=\K\d+")
        # grep -oP: solo el match, con PCRE
        # ttl=\K\d+: \K reinicia el match (no incluye "ttl="), \d+ captura los dígitos
        
        time=$(echo "${output}" | grep -oP "time=\K[\d\.]+")
        # time=\K[\d\.]+: captura el número de ms (puede tener punto decimal)
        
        # Escribir al log usando un bloque { } redirigido
        {
            echo "========== LOG ${log_number} =========="
            echo "Target : ${target_ip}"
            echo "Fecha  : $(date '+%Y-%m-%d %H:%M:%S')"
            echo "Status : UP"
            echo "TTL    : ${ttl:-N/A}"
            # ${var:-valor}: si var está vacía, usar "valor" como default
            echo "Time   : ${time:-N/A} ms"
            echo "======================================"
            echo ""
        } >> "${route_file_ping_logs}"
        # El bloque { } agrupa múltiples echo en una sola redirección append
        # Más eficiente que tener >> en cada echo individual
    fi
}

function executeCommand(){
    local cmd="${1}"
    ensureDirectory
    [[ -z "${cmd}" ]] && return
    
    local stdout stderr
    stdout=$(eval "${cmd}" 2> /tmp/.err)
    # eval ejecuta el string como código Bash
    # stdout se captura en la variable
    # stderr se redirige al archivo temporal
    
    stderr=$(cat /tmp/.err 2>/dev/null)
    rm -f /tmp/.err   # Limpiar inmediatamente
    
    [[ -n "${stdout}" ]] && echo -e "${greenColour}[+] Output:${endColour}\n${stdout}"
    [[ -n "${stderr}" ]] && echo -e "${redColour}[!] Error:${endColour}\n${stderr}"
    # -n: verdadero si el string NO está vacío
}

# --- Main ---
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    if [[ $# -eq 0 ]]; then
        helpPanel
    else
        while getopts "t:p:e:hlc" args; do
            case "${args}" in
                t) pingLog "${OPTARG}" ;;
                p) commonPortScan "${OPTARG}" ;;
                e) executeCommand "${OPTARG}" ;;
                l) showLogs ;;
                c) clearLogs ;;
                h|*) helpPanel ;;
            esac
        done
    fi
fi
```

---

## Estructura de logs generada

```
/tmp/logs/
├── ping_logs.log    ← historial de pings
├── port_logs.log    ← historial de port scans
├── output.txt       ← stdout de comandos ejecutados
└── errors.txt       ← stderr de todos los comandos
```

---

## Resultado esperado

```
[*] Haciendo ping a 192.168.1.1...

[+] Host activo
• IP:   192.168.1.1
• TTL:  64
• Time: 0.456 ms
• Ping log #1 guardado en: /tmp/logs/ping_logs.log
```

---

## Notas técnicas

- El orden de redirecciones importa: `2>&1 > /dev/null` ≠ `> /dev/null 2>&1`
- `{ cmd1; cmd2; } >> archivo` es más eficiente que `>>` en cada comando
- `${var:-default}` es el patrón correcto para valores por defecto sin modificar la variable
- `grep -oP` usa PCRE (Perl-Compatible) — solo disponible si grep fue compilado con soporte PCRE
- `eval` ejecuta strings como código Bash — solo usar con input confiable
- `/tmp` se limpia al reiniciar — para persistencia de logs usar `$HOME` o `/var/log`
- `tee -a` para append simultáneo a pantalla y archivo; sin `-a` sobrescribe
