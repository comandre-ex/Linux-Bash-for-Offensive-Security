# Ejercicio 004 — Scope Manager: Arrays, Persistencia y Búsqueda

**Nivel:** Intermedio  
**Script:** `scope.sh`

---

## Enunciado

Crear un script que gestione un conjunto de IPs objetivo (scope). Debe permitir agregar, listar, contar y buscar IPs. Las IPs se persisten en un archivo de texto, simulando el manejo de scope en una auditoría real.

---

## Teoría

### Arrays en Bash — tipos y diferencias

Bash soporta dos tipos de arrays:

**Arrays indexados** (por defecto):

```bash
declare -a targets
targets=("192.168.1.1" "10.0.0.1" "172.16.0.1")
targets+=("192.168.1.254")   # Agregar elemento al final
echo "${targets[0]}"         # Primer elemento
echo "${targets[-1]}"        # Último elemento
echo "${targets[@]}"         # Todos los elementos
echo "${#targets[@]}"        # Número de elementos
echo "${!targets[@]}"        # Índices del array
```

**Arrays asociativos** (diccionarios / hash maps):

```bash
declare -A data
data["usuario"]="admin"
data["ip"]="192.168.1.1"
echo "${data[usuario]}"
echo "${!data[@]}"   # Todas las claves
echo "${data[@]}"    # Todos los valores
```

Los arrays asociativos requieren `declare -A` explícito. Los indexados se crean automáticamente cuando asignas con índice o usas `+=`.

---

### Memoria vs persistencia

Los arrays en Bash viven exclusivamente en la **memoria del proceso**. Cuando el script termina, el proceso muere y la memoria se libera. No hay estado persistente entre ejecuciones.

Para persistir datos entre ejecuciones del script, necesitas un **archivo**. El archivo actúa como base de datos simple.

Patrones comunes:

```bash
# Escribir al archivo
echo "$ip" >> "$scope_file"

# Leer del archivo
while read -r line; do
    echo "$line"
done < "$scope_file"

# Contar entradas
wc -l < "$scope_file"

# Buscar en el archivo
grep -qx "$ip" "$scope_file"
# -q: silencioso (no imprime), -x: match de línea completa
```

La diferencia entre `grep -q` y `grep -c`:
- `-q`: devuelve exit code 0 si hay match, 1 si no. No imprime nada.
- `-c`: imprime el número de líneas que coinciden.

---

### `grep -x` — match exacto de línea completa

```bash
grep -qx "192.168.1.1" "$scope_file"
```

Sin `-x`, `grep "192.168.1.1"` también matchea `192.168.1.10` y `192.168.1.100` porque son substrings. El flag `-x` ancla el patrón al inicio y fin de la línea, equivalente a `^192.168.1.1$`.

Este es un **falso positivo** clásico en scripts que buscan IPs. Siempre usa `-x` cuando necesites match exacto de línea.

---

### Operadores de test para archivos

```bash
[[ -f "$archivo" ]]   # ¿Es un archivo regular? (existe y no es directorio)
[[ -d "$directorio" ]]# ¿Es un directorio?
[[ -e "$ruta" ]]      # ¿Existe? (cualquier tipo de archivo)
[[ -s "$archivo" ]]   # ¿Existe y tiene tamaño > 0?
[[ -r "$archivo" ]]   # ¿Tiene permiso de lectura?
[[ -w "$archivo" ]]   # ¿Tiene permiso de escritura?
[[ -x "$archivo" ]]   # ¿Tiene permiso de ejecución?
[[ -L "$archivo" ]]   # ¿Es un symbolic link?
```

La diferencia entre `-f` y `-e`:
- `-e` devuelve true para archivos, directorios, symlinks, pipes, sockets, etc.
- `-f` devuelve true solo para archivos regulares (no directorios, no devices)

Para el scope file, usar `-f` es más correcto que `-e`.

---

### Aritmética en Bash — tres formas

**`(( expr ))` — evaluación aritmética:**

```bash
(( count++ ))           # Incremento
(( total = a + b ))     # Asignación con operación
if (( uid >= 1000 )); then ...  # Comparación
```

`(( ))` devuelve exit code 0 si el resultado es distinto de cero, 1 si es cero. Esto lo hace usable directamente en `if` sin necesidad de `[[ ]]`.

**`$(( expr ))` — sustitución aritmética:**

```bash
resultado=$(( a * b ))  # Guarda el resultado en variable
echo $(( 2 ** 10 ))     # 1024
```

**`let` — evaluación (obsoleto):**

```bash
let count++
let "total = a + b"
```

`let` es equivalente a `(( ))` pero menos legible. Preferir siempre `(( ))`.

**Tipos de datos:** Bash solo soporta aritmética de **enteros**. Para decimales, necesitas `bc`, `awk` o `python3`.

---

### `declare` — control de tipos y scope

```bash
declare -i counter=0    # Entero: asignaciones se convierten automáticamente
declare -r CONSTANTE="valor"  # Read-only: no se puede modificar
declare -a array        # Array indexado
declare -A hash         # Array asociativo
declare -g var          # Global: visible fuera de la función donde se declara
declare -x var          # Export: equivale a export
declare -p var          # Imprime la declaración completa de la variable
```

`declare -i` hace que cualquier asignación a la variable se interprete aritméticamente:

```bash
declare -i num
num="3+4"       # num vale 7, no el string "3+4"
num="abc"       # num vale 0
```

---

### Validación de IPs con regex y aritmética

El script usa dos niveles de validación:

**Nivel 1 — Formato con regex:**

```bash
local regex_ip="^([0-9]{1,3}\.){3}[0-9]{1,3}$"
if [[ ! "${ip_address}" =~ $regex_ip ]]; then
    # No tiene formato de IP
fi
```

**Nivel 2 — Rangos con aritmética:**

No implementado en este script (se usa la regex simple). Para una validación completa, añadir:

```bash
IFS='.' read -r -a octetos <<< "$ip_address"
for octeto in "${octetos[@]}"; do
    if (( octeto > 255 )); then
        echo "IP inválida: octeto $octeto fuera de rango"
        return 1
    fi
done
```

---

### Redirección de archivos — `>` vs `>>`

```bash
echo "$ip" > "$scope_file"    # Sobrescribe el archivo (CUIDADO: destruye contenido)
echo "$ip" >> "$scope_file"   # Append: agrega al final sin destruir el contenido
```

En un scope manager, siempre usar `>>`. El `>` borra todas las IPs previas.

---

### `while read` — leer archivo línea por línea

```bash
while read -r line; do
    echo "$line"
done < "$scope_file"
```

`read -r` (raw mode) desactiva la interpretación de `\` como carácter de escape. Sin `-r`, una línea como `192.168.1.\1` se leería como `192.168.1.1`.

La redirección `< "$scope_file"` conecta el archivo al stdin del `while`. El `read` consume una línea de stdin en cada iteración hasta que llega a EOF.

**Patrón alternativo con `while read` en subshell (¡trampa!):**

```bash
# INCORRECTO para variables que necesitas fuera del loop:
cat "$scope_file" | while read -r line; do
    counter=$((counter + 1))
done
echo $counter   # Siempre 0 — el loop corrió en un subshell

# CORRECTO:
while read -r line; do
    counter=$((counter + 1))
done < "$scope_file"
echo $counter   # Valor correcto
```

El pipe `|` siempre crea subshells. Las variables modificadas en el lado derecho del pipe no son visibles en el proceso padre.

---

## El script explicado

```bash
#!/usr/bin/env bash

declare -g scope_file="targets.txt"
# El archivo de scope está en el directorio de trabajo actual.
# En producción, usar ruta absoluta: "${HOME}/.config/scope.txt"

trap finish EXIT
function finish(){
    tput cnorm   # El cursor SIEMPRE vuelve, incluso con exit abrupto
}

trap ctrl_c INT QUIT

function searchTargetToScope(){
    local ip_address="${1}"   # 'local' limita la variable a esta función
    
    if [[ ! -f "$scope_file" ]]; then
        return 1   # El archivo no existe = IP no está en scope
    fi

    # grep -qx: silencioso (-q) y match de línea completa (-x)
    # Si matchea, exit code 0; si no, exit code 1
    if grep -qx "$ip_address" "$scope_file"; then
        local line_num=$(grep -nx "$ip_address" "$scope_file" | cut -d: -f1)
        # -n: imprime número de línea, formato: "N:contenido"
        # cut -d: -f1: extrae el número antes del :
        echo -e "${yellowColour}IP found at index (line)${endColour}${grayColour}:${endColour}${purpleColour} ${line_num}${endColour}"
        return 0
    else
        return 1
    fi
}

function appendToScope(){
    local ip_address="${1}"
    local regex_ip="^([0-9]{1,3}\.){3}[0-9]{1,3}$"

    if [[ ! "${ip_address}" =~ $regex_ip ]]; then
        echo -e "${redColour}[!] Invalid IP address format${endColour}"
        return 1
    fi

    # Redirigir stdout de searchTargetToScope a /dev/null
    # para no mezclar su output con el de appendToScope
    if searchTargetToScope "${ip_address}" > /dev/null; then
        echo -e "${yellowColour}[!] IP already in scope${endColour}"
        return 1
    fi

    echo "$ip_address" >> "$scope_file"
    # >> append: agrega sin borrar el contenido existente
    echo -e "${greenColour}[+] IP added to scope${endColour}${grayColour}:${endColour}${purpleColour} ${ip_address}${endColour}"
}

function listingTargets(){
    if [[ ! -s "$scope_file" ]]; then
        # -s: el archivo existe Y tiene tamaño mayor a cero
        echo -e "${redColour}[!] The scope is empty${endColour}"
        return
    fi

    echo -e "${blueColour}--- Target List ---${endColour}"
    local i=1
    while read -r line; do
        echo -e "${yellowColour}[${endColour}${purpleColour}${i}${endColour}${yellowColour}]${endColour} ${grayColour}${line}${endColour}"
        let i++   # equivalente a (( i++ ))
    done < "$scope_file"
    # < "$scope_file" redirige el archivo al stdin del while
    # El loop corre en el proceso actual, no en subshell
}

function countToTargetsInScope(){
    if [[ -f "$scope_file" ]]; then
        local count=$(wc -l < "$scope_file")
        # wc -l cuenta líneas
        # < "$scope_file" redirige el archivo a wc directamente
        # Sin el <, wc imprimiría también el nombre del archivo
        echo -e "${yellowColour}Total objectives${endColour}${grayColour}:${endColour}${purpleColour} ${count}${endColour}"
    else
        echo -e "${yellowColour}Total objectives${endColour}${grayColour}:${endColour}${purpleColour} 0${endColour}"
    fi
}

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    tput civis

    if [[ $# -eq 0 ]]; then
        helpPanel
    else
        while getopts "a:lcs:h" args; do
            case $args in
                a) appendToScope "${OPTARG}" ;;
                l) listingTargets ;;
                c) countToTargetsInScope ;;
                s) searchTargetToScope "${OPTARG}" || echo -e "${redColour}[!] IP not found${endColour}" ;;
                # El || se ejecuta si searchTargetToScope devuelve exit code != 0
                h) helpPanel; exit 0 ;;
                *) helpPanel; exit 1 ;;
            esac
        done
    fi
fi
```

---

## Resultado esperado

```
[+] IP added to scope: 192.168.1.1
[+] IP added to scope: 10.10.10.5
[!] IP already in scope: 192.168.1.1

--- Target List ---
[1] 192.168.1.1
[2] 10.10.10.5

Total objectives: 2

IP found at index (line): 1
```

---

## Notas técnicas

- Los arrays viven en RAM del proceso. `scope_file` persiste en disco entre ejecuciones.
- `grep -x` evita falsos positivos con IPs que son substrings de otras (192.168.1.1 vs 192.168.1.10)
- `while read < archivo` corre en el proceso padre. `cat archivo | while read` corre en subshell.
- `declare -g` hace variables globales desde funciones; `local` las restringe a la función
- `[[ -s file ]]` verifica existencia Y que no esté vacío — más estricto que `[[ -f file ]]`
- `wc -l < archivo` vs `wc -l archivo`: sin el `<`, wc imprime también el nombre del archivo
