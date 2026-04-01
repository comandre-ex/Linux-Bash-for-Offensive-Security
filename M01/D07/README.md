# Ejercicio 007 - Redirecciones, Pipes y Logging

## Nivel

Intermedio - Avanzado

---

## Enunciado

Crear un script `recon_log.sh` que ejecute tareas de reconocimiento y guarde correctamente el output usando redirecciones y pipes.

---

## Objetivo

* Dominar redirecciones (`>`, `>>`, `2>`, `2>&1`, `&>`)
* Manejar stdout y stderr correctamente
* Guardar logs estructurados
* Usar `tee` para salida dual (pantalla + archivo)
* Capturar errores y códigos de salida

---

## Concepto

### File Descriptors

```bash
0 → stdin
1 → stdout
2 → stderr
```

---

### Redirecciones clave

```bash
>        # sobrescribe
>>       # append
2>       # errores
2>&1     # stderr → stdout
&>       # todo junto
```

---

### /dev/null

```bash
2>/dev/null
```

Descarta errores (muy usado en enumeración).

---

### tee

```bash
comando | tee archivo.txt
```

* Muestra en pantalla
* Guarda en archivo

---

### Captura de errores

```bash
echo $?
```

* `0` → éxito
* `!= 0` → error

---

## Conceptos clave

* Logging profesional
* Manejo de errores
* Redirección avanzada
* Automatización de tareas

---

## Solución

```bash
#!/bin/bash

# Colores
green="\033[0;32m"
red="\033[0;31m"
yellow="\033[1;33m"
blue="\033[0;34m"
reset="\033[0m"

LOG_DIR="logs"

# Cleanup
function cleanup() {
    tput cnorm
}
trap cleanup EXIT INT

tput civis

# Crear logs si no existen
mkdir -p "$LOG_DIR"

function helpPanel() {
    echo -e "${yellow}Uso:${reset} $0 [opciones]"
    echo "-t <IP>    Ping"
    echo "-p <IP>    Scan puertos"
    echo "-e <cmd>   Ejecutar comando"
    echo "-l         Ver logs"
    echo "-c         Limpiar logs"
    echo "-h         Ayuda"
}

function timestamp() {
    date '+%H:%M:%S'
}

function doPing() {
    local ip="$1"

    echo -e "${blue}[*] Pinging $ip${reset}"

    echo "[$(timestamp)] Ping a $ip" | tee -a "$LOG_DIR/ping.txt"

    ping -c 1 "$ip" 2>>"$LOG_DIR/errors.txt" | tee -a "$LOG_DIR/ping.txt"

    echo "[$(timestamp)] Exit code: $?" >> "$LOG_DIR/ping.txt"
}

function scanPorts() {
    local ip="$1"

    echo -e "${blue}[*] Scanning $ip${reset}"

    echo "[$(timestamp)] Scan a $ip" | tee -a "$LOG_DIR/ports.txt"

    # Escaneo simple con nc
    for port in 21 22 80 443 8080; do
        nc -zv "$ip" "$port" 2>>"$LOG_DIR/errors.txt" \
        | tee -a "$LOG_DIR/ports.txt"
    done

    echo "[$(timestamp)] Scan terminado" >> "$LOG_DIR/ports.txt"
}

function execCmd() {
    local cmd="$1"

    echo -e "${blue}[*] Ejecutando: $cmd${reset}"

    echo "[$(timestamp)] CMD: $cmd" >> "$LOG_DIR/output.txt"

    eval "$cmd" > >(tee -a "$LOG_DIR/output.txt") \
                 2>>"$LOG_DIR/errors.txt"

    echo "[$(timestamp)] Exit code: $?" >> "$LOG_DIR/output.txt"
}

function showLogs() {
    echo -e "${green}--- PING ---${reset}"
    cat "$LOG_DIR/ping.txt" 2>/dev/null

    echo -e "${green}--- PORTS ---${reset}"
    cat "$LOG_DIR/ports.txt" 2>/dev/null

    echo -e "${green}--- OUTPUT ---${reset}"
    cat "$LOG_DIR/output.txt" 2>/dev/null

    echo -e "${red}--- ERRORS ---${reset}"
    cat "$LOG_DIR/errors.txt" 2>/dev/null
}

function cleanLogs() {
    rm -f "$LOG_DIR"/*.txt 2>/dev/null
    echo -e "${red}[*] Logs eliminados${reset}"
}

# Flags
while getopts "t:p:e:lch" opt; do
    case $opt in
        t) doPing "$OPTARG" ;;
        p) scanPorts "$OPTARG" ;;
        e) execCmd "$OPTARG" ;;
        l) showLogs ;;
        c) cleanLogs ;;
        h) helpPanel ;;
        *) helpPanel ;;
    esac
done
```

---

## Explicación

1. Se crean logs automáticamente
2. Cada acción agrega timestamp
3. `tee` duplica salida (pantalla + archivo)
4. `stderr` siempre va a `errors.txt`
5. Se captura `$?` después de cada ejecución
6. Se usan redirecciones avanzadas (`2>>`, `> >()`)

---

## Notas técnicas

* `2>> file` → acumula errores
* `> >(tee ...)` → redirección avanzada (process substitution)
* `eval` permite ejecutar comandos dinámicos
* `nc -zv` simula escaneo rápido
* `mkdir -p` evita errores si el dir ya existe

---

## Estructura de logs

```text
logs/
├── ping.txt
├── ports.txt
├── output.txt
└── errors.txt
```

---

## Resultado esperado

```text
[*] Pinging 10.10.10.1

[12:00:01] Ping a 10.10.10.1
64 bytes from 10.10.10.1: icmp_seq=1 ttl=64 time=0.23 ms
[12:00:01] Exit code: 0
```

