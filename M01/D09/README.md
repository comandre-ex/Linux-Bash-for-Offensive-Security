# Ejercicio 009 — awk como Motor de Procesamiento

**Nivel:** Intermedio — Avanzado  
**Script:** `awk_recon.sh`

---

## Enunciado

Crear una herramienta de auditoría del sistema que use `awk` como motor principal de procesamiento para analizar procesos, red, usuarios del sistema y logs. Aprenderás awk no como un comando más, sino como un lenguaje de programación completo.

---

## Teoría

### ¿Qué es awk realmente?

`awk` no es solo una herramienta de línea de comandos — es un **lenguaje de programación completo** diseñado específicamente para procesamiento de texto estructurado. Fue creado en 1977 por Alfred Aho, Peter Weinberger y Brian Kernighan (las iniciales forman el nombre).

**Modelo de ejecución de awk:**

```
Para cada línea de entrada:
    Para cada regla: PATRON { ACCION }
        Si la línea coincide con PATRON:
            Ejecutar ACCION
```

Es un **motor de reglas** — defines patrones y acciones, awk se encarga de iterar.

---

### Estructura de un programa awk

```awk
BEGIN { 
    # Se ejecuta UNA VEZ antes de procesar cualquier línea
    # Inicializar variables, imprimir cabeceras, etc.
}

/patrón/ { 
    # Se ejecuta para cada línea que coincida con el patrón (regex)
    acción
}

condición { 
    # Se ejecuta para cada línea donde la condición sea verdadera
    acción
}

{ 
    # Sin patrón: se ejecuta para CADA línea
    acción
}

END { 
    # Se ejecuta UNA VEZ después de procesar todas las líneas
    # Imprimir totales, resúmenes, etc.
}
```

---

### Variables predefinidas de awk

| Variable   | Descripción                                                     |
|------------|-----------------------------------------------------------------|
| `NR`       | Number of Records — número de línea actual (acumulativo)        |
| `NF`       | Number of Fields — número de campos en la línea actual          |
| `$0`       | La línea completa                                               |
| `$1`       | Primer campo                                                    |
| `$2`       | Segundo campo                                                   |
| `$NF`      | Último campo (campo número NF)                                  |
| `$(NF-1)`  | Penúltimo campo                                                 |
| `FS`       | Field Separator — separador de campos (default: whitespace)     |
| `OFS`      | Output Field Separator — separador en el output                 |
| `RS`       | Record Separator — separador de registros (default: newline)    |
| `ORS`      | Output Record Separator                                         |
| `FILENAME` | Nombre del archivo que se está procesando                       |

---

### Separador de campos

Por defecto, awk separa campos por **cualquier cantidad de whitespace** (espacios o tabs). Esto lo hace ideal para procesar output de comandos como `ps`, `ls -l`, `ss`.

Para cambiar el separador:

```bash
# Con flag -F:
awk -F: '{print $1}' /etc/passwd    # separador ':'

# Con FS en BEGIN:
awk 'BEGIN{FS=":"} {print $1}' /etc/passwd
```

El separador puede ser una regex:

```bash
awk -F'[:/]' '{print $1, $3}' archivo   # separar por ':' o '/'
```

---

### `printf` en awk — output formateado

```bash
awk '{printf "%-15s %-6s %s\n", $1, $3, $7}'
```

`printf` en awk funciona igual que en C:

| Formato | Descripción                                    |
|---------|------------------------------------------------|
| `%s`    | String                                         |
| `%d`    | Entero decimal                                 |
| `%f`    | Flotante                                       |
| `%-15s` | String alineado a la izquierda en 15 caracteres|
| `%10d`  | Entero en campo de 10, alineado a la derecha   |
| `%05d`  | Entero con ceros a la izquierda                |

---

### `NR` — filtrado por número de línea

```bash
awk 'NR>1 && NR<=11 {print $0}'
# Imprime líneas 2 a 11 (salta la primera — cabecera)

awk 'NR==1 {next} {print}'
# next: salta al siguiente registro sin ejecutar más acciones
```

---

### `split()` — dividir strings en awk

```bash
awk '{split($5, a, ":"); print a[length(a)]}'
```

`split(string, array, separador)`:
- Divide `string` usando `separador`
- Almacena los campos en `array` con índices 1, 2, 3...
- Devuelve el número de campos
- `length(array)` da el número de elementos → `a[length(a)]` es el último

Ejemplo para extraer puertos de `ss -tulnp`:

```
Local Address:Port → "0.0.0.0:22"
split("0.0.0.0:22", a, ":")
→ a[1]="0.0.0.0", a[2]="22"
→ a[length(a)] = a[2] = "22"
```

---

### Arrays en awk — acumuladores

```bash
awk '{ip[$1]++} END{for(i in ip) print ip[i], i}' access.log | sort -rn
```

`ip[$1]++` — crea un array asociativo donde la clave es la IP (`$1`) y el valor es el contador. Cada vez que aparece la misma IP, su contador incrementa.

El bloque `END` se ejecuta después de procesar todo el archivo, cuando ya tenemos todos los conteos.

`for(i in ip)` itera sobre todas las claves del array.

Este es el patrón clásico para **contar frecuencias** en awk:

```awk
{ contador[$campo]++ }
END {
    for (clave in contador) {
        print contador[clave], clave
    }
}
```

---

### Condiciones y comparaciones en awk

```bash
awk 'NR>1 {print}'          # Número de línea mayor a 1
awk '$3 >= 1000 {print $1}' # Tercer campo >= 1000
awk '$7 !~ /nologin|false/' # Séptimo campo NO coincide con regex
awk '/^root/ {print}'       # Líneas que empiezan con "root"
awk '$1 == "root" {print}'  # Primer campo exactamente "root"
```

El operador `~` es el match de regex en awk:
- `$7 ~ /nologin/` — el campo 7 contiene "nologin"
- `$7 !~ /nologin/` — el campo 7 NO contiene "nologin"

---

### awk vs grep vs sed — cuándo usar cada uno

| Herramienta | Mejor para                                          |
|-------------|-----------------------------------------------------|
| `grep`      | Filtrar líneas por patrón. Rápido y simple.         |
| `sed`       | Transformar texto: reemplazos, inserciones, deletes |
| `awk`       | Procesamiento estructurado: campos, cálculos, tablas|

Regla práctica:
- ¿Solo necesitas saber si hay match? → `grep -q`
- ¿Necesitas extraer o transformar texto simple? → `grep -o` o `sed`
- ¿Necesitas trabajar con columnas, hacer cálculos, tablas? → `awk`

---

## El script explicado

```bash
# --- List Top Processes ---
function get_top_process(){
    echo -e "\n${blueColour}--- Top 10 Procesos por CPU ---${endColour}"
    printf "${turquoiseColour}%-10s %-10s %s${endColour}\n" "USER" "%CPU" "COMMAND"
    
    ps aux --sort=-%cpu | awk 'NR>1 && NR<=11 {printf "%-10s %-10s %s\n", $1, $3, $11}'
    # ps aux: lista todos los procesos con info extendida
    # --sort=-%cpu: ordena por CPU descendente (- = descendente)
    # awk NR>1: salta la cabecera (primera línea)
    # awk NR<=11: toma solo las primeras 10 líneas de datos
    # $1=usuario, $3=%CPU, $11=comando (con ruta)
    # printf con %-10s: alineación izquierda en campo de 10 chars
}

# --- Network Mapping ---
function get_network_audit(){
    while read -r proto _ _ _ local_addr _ process_info; do
    # read divide la línea de ss en campos
    # El _ descarta campos que no nos interesan
    # local_addr = "0.0.0.0:22" o ":::443"
    
        local port="${local_addr##*:}"
        # ##*: → elimina hasta el último ':' → queda solo el puerto
        
        local ip="${local_addr%%:*}"
        # %%:* → elimina desde el primer ':' → queda la IP
        # Para IPv6 esto puede dar "*" o "::" — se maneja abajo
        
        [[ "$ip" == "*" ]] && ip="0.0.0.0"
        # Normalizar: ss usa "*" para "todas las interfaces"

        # Extraer nombre y PID del proceso con regex y BASH_REMATCH:
        local display_proc="-"
        if [[ $process_info =~ users:\(\(\"([^\"]+)\",pid=([0-9]+) ]]; then
            display_proc="${BASH_REMATCH[1]} (${BASH_REMATCH[2]})"
            # BASH_REMATCH[1] → nombre del proceso (primer grupo de captura)
            # BASH_REMATCH[2] → PID (segundo grupo)
        fi
        
        printf "%-7s %-15s %-7s %s\n" "$proto" "$ip" "$port" "$display_proc"
    done < <(ss -tulnp | tail -n +2)
    # tail -n +2: salta la primera línea (cabecera de ss)
    # < <(...): process substitution — el while corre en el proceso padre
}

# --- Get Users ---
function get_users(){
    while IFS=':' read -r user _ uid _ _ _ shell; do
    # El _ descarta campos que no necesitamos
    # user=$1, uid=$3, shell=$7
    
        [[ "${shell}" =~ nologin|false ]] && continue
        # =~ para regex: si shell contiene "nologin" o "false", saltar
        # continue: salta al siguiente ciclo del while
        
        printf "%-15s %-6s %s\n" "$user" "$uid" "$shell"
    done < "/etc/passwd"
}

# --- Analyze Log ---
function analyze_log(){
    local log_file="$1"
    [[ ! -f "$log_file" ]] && { echo -e "${redColour}[!] Error${endColour}"; return 1; }
    # { cmd; } agrupa comandos — equivale al then de un if en una línea

    grep -oE "\b([0-9]{1,3}\.){3}[0-9]{1,3}\b" "$log_file" | sort | uniq -c | sort -rn | \
    awk '{printf "%-10s %-15s\n", $1, $2}'
    # grep -oE extrae solo las IPs
    # sort | uniq -c: cuenta ocurrencias (uniq necesita input ordenado)
    # sort -rn: ordena por número en reversa (más frecuente primero)
    # awk formatea en dos columnas
}

# --- Summary ---
function summary(){
    local total_users=$(awk -F: '!/nologin|false/ {count++} END{print count}' /etc/passwd)
    # -F: → separador ':'
    # !/nologin|false/ → líneas que NO contienen esas palabras
    # {count++} → incrementa contador
    # END{print count} → imprime el total al final
    
    local total_ports=$(ss -tuln | tail -n +2 | wc -l)
    local total_process=$(ps aux | tail -n +2 | wc -l)
    
    echo -e "${yellowColour}Usuarios Reales:${endColour} $total_users"
    echo -e "${yellowColour}Puertos Abiertos:${endColour} $total_ports"
    echo -e "${yellowColour}Procesos Totales:${endColour} $total_process"
}
```

---

## Cheat sheet de awk para pentesting

```bash
# Top procesos por CPU:
ps aux --sort=-%cpu | awk 'NR>1 && NR<=11 {print $1, $3, $11}'

# Extraer campo N de CSV con separador X:
awk -F'X' '{print $N}' archivo

# Líneas que contienen patrón:
awk '/patron/ {print}' archivo

# Contar ocurrencias de campo:
awk '{count[$1]++} END{for(k in count) print count[k], k}' | sort -rn

# Calcular suma de columna:
awk '{sum += $3} END {print "Total:", sum}' archivo

# Imprimir entre línea N y M:
awk 'NR>=N && NR<=M' archivo

# Último campo de cada línea:
awk '{print $NF}' archivo

# Líneas con más de N campos:
awk 'NF > N' archivo

# Filtrar por valor de campo:
awk '$3 > 1000 {print $1, $3}' /etc/passwd
```

---

## Resultado esperado

```
--- Top 10 Procesos por CPU ---
USER       %CPU       COMMAND
root       45.2       /usr/bin/python3
kali       12.1       /usr/bin/code
...

--- Usuarios con Shell Activa ---
USER            UID    SHELL
root            0      /bin/bash
kali            1000   /usr/bin/zsh

--- Resumen del Sistema ---
Usuarios Reales:  3
Puertos Abiertos: 8
Procesos Totales: 124
```

---

## Notas técnicas

- `awk` lee línea por línea usando un buffer interno — no carga el archivo completo en memoria
- `NR` es acumulativo entre archivos; `FNR` es el número de línea por archivo individual
- Los arrays de awk son asociativos por defecto (siempre strings como clave)
- `printf` en awk no añade newline automáticamente — siempre incluir `\n`
- `split()` retorna el número de campos, útil para validar que el split fue exitoso
- `$NF` y `$(NF-1)` son formas idiomáticas de acceder a los últimos campos
- `awk -F'[:/]'` acepta clases de caracteres como separador (multi-separator)
