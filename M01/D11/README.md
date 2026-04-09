# Ejercicio 011 — Pipes, Paralelismo y FIFOs

**Nivel:** Intermedio — Avanzado  
**Script:** `pipe_scanner.sh`

---

## Enunciado

Construir una herramienta de descubrimiento de hosts (ping sweep) que escanee una red completa usando procesamiento en paralelo con `xargs`, leer resultados en tiempo real con `while read`, y generar un resumen con estadísticas. Introducción al paralelismo en Bash y a los mecanismos de comunicación entre procesos.

---

## Teoría

### Pipes anónimos — la base de todo

Un **pipe** (`|`) es un canal de comunicación unidireccional entre dos procesos. Cuando Bash encuentra `cmd1 | cmd2`:

1. El kernel crea un **pipe anónimo** — un buffer circular en memoria del kernel
2. El stdout (FD 1) de `cmd1` se redirige a la escritura del pipe
3. El stdin (FD 0) de `cmd2` se redirige a la lectura del pipe
4. Ambos procesos corren **concurrentemente** — no secuencialmente

```
cmd1 → [pipe buffer en kernel] → cmd2
```

Características del pipe anónimo:
- **Capacidad limitada**: el buffer del kernel tiene tamaño fijo (típicamente 64KB en Linux)
- **Bloqueante**: si `cmd1` llena el buffer y `cmd2` no lee, `cmd1` se bloquea. Si `cmd2` intenta leer y el buffer está vacío, `cmd2` se bloquea.
- **Sin nombre en el filesystem**: no aparece en `ls`, no persiste al cerrar los procesos

---

### El problema de los subshells y las variables

```bash
# Trampa clásica:
total=0
seq 1 254 | while read ip; do
    ((total++))
done
echo $total   # 0 ← INCORRECTO
```

El problema: el `while` en el lado derecho de `|` corre en un **subshell**. Las modificaciones a `total` en el subshell no afectan al proceso padre.

**Solución: Process Substitution**

```bash
total=0
while read ip; do
    ((total++))
done < <(seq 1 254)
echo $total   # 254 ← CORRECTO
```

`< <(cmd)` — el `while` corre en el proceso padre. Solo `cmd` corre en subshell.

---

### `xargs` — paralelismo real

`xargs` construye y ejecuta comandos con argumentos leídos de stdin. Con `-P`, ejecuta múltiples instancias en paralelo.

```bash
seq 1 254 | xargs -I{} -P 20 bash -c 'ping -c1 -W1 192.168.1.{} 2>/dev/null'
```

| Flag   | Descripción                                                      |
|--------|------------------------------------------------------------------|
| `-I{}` | Placeholder — `{}` se reemplaza por cada argumento de stdin      |
| `-P N` | Ejecutar hasta N procesos en paralelo                            |
| `-n N` | Tomar N argumentos por invocación del comando                    |
| `-t`   | Verbose — imprime el comando antes de ejecutarlo                 |

Con `-P 20` y 254 IPs, `xargs` lanzará hasta 20 procesos de ping simultáneamente, procesando la red completa en ~254/20 ≈ 13 "rondas" en vez de 254 ejecuciones secuenciales.

**Ventaja de velocidad:** Con `ping -W 1` (timeout de 1 segundo), un escaneo secuencial tomaría ≥254 segundos para hosts que no responden. Con 20 procesos en paralelo, ~13 segundos.

---

### `export -f` — exportar funciones a subshells

`xargs` lanza nuevos procesos `bash` para ejecutar comandos. Estos procesos hijos no heredan las funciones definidas en el script padre — solo heredan las variables de entorno.

```bash
function run_task(){
    local ip=$1
    ping -c1 -W1 "$ip" > /dev/null 2>&1 && echo "OK $ip" || echo "FAIL $ip"
}

export -f run_task   # Exporta la función como variable de entorno especial
# Bash serializa la función como: BASH_FUNC_run_task%%=() { ... }

seq 1 254 | xargs -I{} -P 20 bash -c 'run_task 192.168.1.{}'
# Cada bash hijo puede encontrar run_task porque fue exportada
```

Sin `export -f`, los procesos hijos de `xargs` no encontrarían `run_task` y el comando fallaría con "command not found".

---

### Inyección de comandos — la forma segura con `xargs`

```bash
# INSEGURO — vulnerable a inyección:
seq 1 254 | xargs -I{} bash -c "run_task 192.168.1.{}"
# Si {} contiene caracteres especiales como ; & | etc., se ejecutarían como código

# SEGURO — usando $1 como argumento posicional:
seq 1 254 | xargs -I{} -P 20 bash -c 'run_task "$1"' _ "192.168.1.{}"
# En bash -c 'cmd' _ arg:
# _ es $0 (nombre del script) — convención para indicar "placeholder"
# "192.168.1.{}" es $1 — se pasa como argumento, no se interpreta como código
```

La diferencia: en la versión segura, `"192.168.1.{}"` se pasa como argumento a `bash -c`, no se interpola en el string del comando. Los caracteres especiales en `$1` no se ejecutan.

---

### `$SECONDS` — medir tiempo de ejecución

`SECONDS` es una variable especial de Bash que contiene el número de segundos transcurridos desde que Bash arrancó (o desde que fue asignada).

```bash
START_TIME=$SECONDS    # Guardar tiempo de inicio
# ... operaciones ...
DURATION=$((SECONDS - START_TIME))    # Calcular duración
echo "Tiempo: ${DURATION}s"
```

Es la forma más simple de medir duración en scripts Bash, sin necesidad de `date`.

---

### FIFOs — Named Pipes

Un **FIFO** (First In, First Out) es como un pipe anónimo pero **tiene nombre en el filesystem**. Se crea con `mkfifo`.

```bash
mkfifo /tmp/mi_canal
```

Aparece en `ls` como tipo `p` (pipe):

```
prw-r--r-- 1 kali kali 0 Apr  9 12:00 /tmp/mi_canal
```

**Características:**
- **Bloqueante**: si nadie escribe, el lector espera. Si nadie lee, el escritor espera.
- **Persistente**: el archivo existe hasta que se borra con `rm`
- **Accesible por múltiples procesos**: cualquier proceso con permisos puede leer/escribir

**Ejemplo básico — productor/consumidor:**

```bash
mkfifo /tmp/canal

# Terminal 1 (consumidor):
while read line < /tmp/canal; do
    echo "Recibido: $line"
done

# Terminal 2 (productor):
echo "hola" > /tmp/canal
echo "mundo" > /tmp/canal
```

**Cuándo usar FIFO vs pipe anónimo:**

| Situación                          | Usar           |
|------------------------------------|----------------|
| Dos comandos en el mismo pipeline  | Pipe `\|`      |
| Procesos en scripts diferentes     | FIFO           |
| Comunicación bidireccional         | FIFO (par)     |
| Debugging / logging de pipes       | FIFO           |
| Producer-consumer asíncrono        | FIFO           |

**El script `pipe_scanner.sh` usa pipes anónimos**, no FIFOs. Pero el concepto es el mismo — un proceso produce datos, otro los consume, el buffer del kernel los coordina.

---

### `tee -a` — logging simultáneo

```bash
echo -e "$msg" | tee -a "$OUTPUT_FILE"
# Imprime en terminal Y agrega al archivo
```

Sin `tee`, tendrías que elegir: imprimir O guardar. `tee` hace ambos.

La diferencia entre `tee` y la redirección:

```bash
cmd > archivo     # Solo guarda, no imprime
cmd | tee archivo # Imprime Y guarda
```

---

### `ping` — extraer TTL para identificar OS

El TTL (Time To Live) del ICMP disminuye 1 por cada router que atraviesa. El valor inicial es característico del sistema operativo:

| TTL inicial | Sistema operativo probable |
|-------------|---------------------------|
| 64          | Linux / Unix               |
| 128         | Windows                    |
| 255         | Cisco IOS / Solaris        |

Si recibes un ping con TTL=62, el host probablemente es Linux que pasó por 2 routers (64-2=62).

```bash
ping_output=$(ping -c1 -W1 "$ip" 2>/dev/null)
ttl=$(echo "$ping_output" | grep -oP 'ttl=\K\d+')
```

`grep -oP 'ttl=\K\d+'`:
- `-o`: solo el match
- `-P`: PCRE
- `ttl=\K`: coincide con "ttl=" pero no lo incluye en el output (`\K` resetea)
- `\d+`: captura el número

---

## El script explicado

```bash
#!/usr/bin/env bash

declare -i ok_task=0
declare -i fail_task=0

trap ctrl_c INT
trap 'tput cnorm; echo -e "${endColour}"' EXIT
# trap EXIT: el cursor vuelve y los colores se resetean al salir

function run_task(){
    local ip=$1
    local ping_output
    
    ping_output=$(ping -c 1 -W 1 "$ip" 2>/dev/null)
    # -c 1: solo un paquete ICMP
    # -W 1: timeout de 1 segundo (sin respuesta en 1s = host down)
    # 2>/dev/null: silencia stderr de ping
    
    if [ $? -eq 0 ]; then
        # ping devolvió 0 = host activo
        local ttl=$(echo "$ping_output" | grep -oP 'ttl=\K\d+')
        echo "OK $ip $ttl"   # Formato: "OK IP TTL"
    else
        echo "FAIL $ip"      # Formato: "FAIL IP"
    fi
}
export -f run_task
# CRÍTICO: sin export -f, los subshells de xargs no encontrarían esta función

if [ "${BASH_SOURCE[0]}" == "$0" ]; then
    tput civis
    START_TIME=$SECONDS   # Tiempo de inicio para medir duración total
    PARALLEL=1            # Default: secuencial (1 proceso a la vez)
    OUTPUT_FILE=""
    RANGE=""

    while getopts "r:po:h" args; do
        case "${args}" in
            r) RANGE=$OPTARG ;;
            p) PARALLEL=20 ;;
            # -p activa el modo paralelo: 20 procesos simultáneos
            o) OUTPUT_FILE=$OPTARG ;;
            h|*) helpPanel ;;
        esac
    done

    [[ -z "$RANGE" ]] && helpPanel
    # -z: vacío. Si no se proporcionó -r, mostrar ayuda y salir

    echo -e "${blueColour}[*] Iniciando escaneo...${endColour}"

    # --- PIPELINE PRINCIPAL ---
    # La magia está en la combinación de < <() con el while
    while read -r status ip ttl; do
    # read -r: raw mode — no interpreta backslashes
    # Lee cada línea del output de run_task: "OK/FAIL IP [TTL]"
    
        if [[ "$status" == "OK" ]]; then
            msg="${greenColour}[+] $ip → OK (ttl=$ttl)${endColour}"
            ((ok_task++))
        else
            msg="${redColour}[!] $ip → FAILED${endColour}"
            ((fail_task++))
        fi

        if [[ -n "$OUTPUT_FILE" ]]; then
            echo -e "$msg" | tee -a "$OUTPUT_FILE"
            # tee -a: imprime Y agrega al archivo
        else
            echo -e "$msg"
        fi
        
    done < <(seq 1 254 | xargs -I{} -P "$PARALLEL" bash -c 'run_task "$1"' _ "${RANGE}.{}")
    #         ↑ El while lee el output de este comando
    #
    # seq 1 254: genera números 1, 2, 3, ..., 254
    # |: pasa a xargs
    # xargs -I{}: reemplaza {} con cada número
    # -P "$PARALLEL": hasta PARALLEL procesos concurrentes
    # bash -c 'run_task "$1"' _ "${RANGE}.{}":
    #   - bash -c 'cmd' nombre arg1 arg2
    #   - _ es $0 (nombre del script, convención)
    #   - "${RANGE}.{}" es $1 → la IP completa (ej: "192.168.1.1")
    #   - Dentro de bash -c, run_task está disponible por el export -f

    # --- RESUMEN FINAL ---
    DURATION=$((SECONDS - START_TIME))
    echo -e "\n${grayColour}---------------------------------------${endColour}"
    echo -e "${blueColour}Hosts UP: ${greenColour}$ok_task${endColour}${blueColour} | Hosts DOWN: ${redColour}$fail_task${endColour}"
    echo -e "${blueColour}Tiempo total: ${yellowColour}${DURATION}s${endColour}"
    echo -e "${grayColour}---------------------------------------${endColour}"
fi
```

---

## Diferencia de velocidad: secuencial vs paralelo

```
# Modo secuencial (-P 1):
# 254 hosts × 1s timeout = ~254 segundos para una red completa (worst case)

# Modo paralelo (-P 20):
# 254 hosts / 20 paralelos = ~13 rondas × 1s = ~13 segundos

# Modo paralelo agresivo (-P 100):
# 254 hosts / 100 paralelos = ~3 rondas × 1s = ~3 segundos
# (limitado por el ancho de banda y los descriptores de archivo abiertos)
```

---

## Resultado esperado

```
[*] Iniciando escaneo...
[+] 192.168.1.1 → OK (ttl=64)
[!] 192.168.1.2 → FAILED
[+] 192.168.1.10 → OK (ttl=128)
[!] 192.168.1.11 → FAILED
...

---------------------------------------
Hosts UP: 12 | Hosts DOWN: 242
Tiempo total: 14s
---------------------------------------
```

---

## Notas técnicas

- `< <(cmd)` (process substitution) es la solución al problema de variables en subshells de pipes
- `export -f` serializa funciones Bash en variables de entorno — los hijos la deserializan automáticamente
- La forma segura con `bash -c 'cmd "$1"' _ arg` previene inyección de comandos en xargs
- `-W 1` en ping reduce el timeout a 1 segundo — crítico para velocidad del scan
- `$SECONDS` es una variable especial de Bash, no una llamada al sistema — costo cero
- Los FIFOs bloquean escritores y lectores — el comportamiento bloqueante es por diseño
- `tee -a` es I/O doble pero no hay forma de evitarlo si necesitas output dual
- TTL del ICMP response puede usarse para fingerprinting de OS básico
