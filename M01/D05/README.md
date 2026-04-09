# Ejercicio 005 — Manipulación de Strings: Expansión de Parámetros

**Nivel:** Intermedio  
**Script:** `str_ops.sh`

---

## Enunciado

Crear un script que reciba un string en formato `usuario:contraseña:ip` y extraiga, transforme y muestre cada campo usando exclusivamente **expansión de parámetros de Bash**, sin herramientas externas como `cut`, `awk` o `sed`.

---

## Teoría

### Expansión de parámetros — por qué importa

Cuando usas `cut`, `awk` o `sed`, Bash hace un `fork()` + `execve()` para crear un nuevo proceso. Eso tiene un costo real en tiempo y recursos.

La expansión de parámetros `${...}` ocurre **directamente en el intérprete de Bash**, en memoria, sin crear procesos externos. Para scripts que procesan miles de líneas en loops, la diferencia es significativa.

Además, entender la expansión de parámetros te permite escribir código más portátil y elegante.

---

### Mapa completo de expansión de parámetros

#### Longitud

```bash
${#var}
# Número de caracteres del string
str="hola mundo"
echo ${#str}   # 10
```

#### Substring

```bash
${var:offset:length}
# Extrae 'length' caracteres comenzando en 'offset' (base 0)
str="abcdefgh"
echo ${str:2:3}    # cde   (empieza en índice 2, toma 3)
echo ${str:5}      # fgh   (desde índice 5 hasta el final)
echo ${str: -3}    # fgh   (3 caracteres desde el final, nota el espacio)
```

#### Uppercase / Lowercase

```bash
${var^^}   # Todo a mayúsculas
${var,,}   # Todo a minúsculas
${var^}    # Solo primer carácter a mayúscula
${var,}    # Solo primer carácter a minúscula
${var^^[aeiou]}  # Solo las vocales a mayúsculas
```

#### Reemplazo

```bash
${var/patron/reemplazo}    # Primera ocurrencia
${var//patron/reemplazo}   # Todas las ocurrencias
${var/#patron/reemplazo}   # Solo si el string EMPIEZA con el patrón
${var/%patron/reemplazo}   # Solo si el string TERMINA con el patrón
```

Ejemplo:

```bash
str="uno:dos:tres"
echo ${str/:/→}    # uno→dos:tres  (solo la primera)
echo ${str//:/→}   # uno→dos→tres  (todas)
```

---

### Eliminación de prefijos y sufijos — el patrón más importante

Estas son las operaciones más usadas en parsing y pentesting:

```bash
${var#patron}    # Elimina el prefijo más CORTO que coincida con el patrón
${var##patron}   # Elimina el prefijo más LARGO que coincida con el patrón
${var%patron}    # Elimina el sufijo más CORTO que coincida con el patrón
${var%%patron}   # Elimina el sufijo más LARGO que coincida con el patrón
```

**Regla para recordarlo:**
- `#` = opera desde el inicio (piénsalo como "cortar la cabeza")
- `%` = opera desde el final (piénsalo como "cortar la cola")
- Uno solo (`#` o `%`) = coincidencia más corta (lazy/greedy mínimo)
- Doble (`##` o `%%`) = coincidencia más larga (greedy máximo)

**El patrón usa globbing, NO regex:**

| Glob | Significado                           |
|------|---------------------------------------|
| `*`  | Cualquier secuencia de caracteres     |
| `?`  | Exactamente un carácter               |
| `[abc]` | Uno de los caracteres listados    |
| `[a-z]` | Un carácter en el rango           |

Los globs son más simples que regex. `*` en glob = `.*` en regex (cualquier cosa, incluido vacío).

---

### Parsing de `usuario:password:ip` — análisis detallado

Sea `str="Admin:P@ssw0rd:192.168.1.50"`:

**Extraer usuario (todo antes del primer `:`):**

```bash
${str%%:*}
```
- `%%` = eliminar sufijo más largo
- `:*` = un `:` seguido de cualquier cosa
- El sufijo más largo que empieza con `:` es `:P@ssw0rd:192.168.1.50`
- Resultado: `Admin`

**Extraer IP (todo después del último `:`):**

```bash
${str##*:}
```
- `##` = eliminar prefijo más largo
- `*:` = cualquier cosa seguida de `:`
- El prefijo más largo que termina con `:` es `Admin:P@ssw0rd:`
- Resultado: `192.168.1.50`

**Extraer password (el campo del medio):**

```bash
temp="${str#*:}"         # Elimina "Admin:" → "P@ssw0rd:192.168.1.50"
password="${temp%:*}"    # Elimina ":192.168.1.50" → "P@ssw0rd"
```

Paso a paso:
1. `${str#*:}` — `#*:` elimina el prefijo más corto que termina en `:` → quita `Admin:`
2. `${temp%:*}` — `%:*` elimina el sufijo más corto que empieza en `:` → quita `:192.168.1.50`

---

### Arrays asociativos como diccionarios

```bash
declare -A data
data["Input"]="$1"
data["Usuario"]="${1%%:*}"
data["IP"]="${1##*:}"

for key in "Usuario" "IP" "Longitud"; do
    echo "${data[$key]}"
done
```

`declare -A` crea un hash map. Las claves son strings, los valores son strings. El orden de iteración no está garantizado — por eso se itera sobre una lista explícita de claves en el orden deseado.

---

### Validación con regex antes de parsear

```bash
local regex="^[^:]+:[^:]+:([0-9]{1,3}\.){3}[0-9]{1,3}$"
if [[ "$input" =~ $regex ]]; then
    return 0   # Formato válido
fi
```

Desglose del patrón:
- `^` — inicio del string
- `[^:]+` — uno o más caracteres que NO sean `:` (el usuario)
- `:` — separador literal
- `[^:]+` — uno o más caracteres que no sean `:` (la contraseña)
- `:` — separador literal
- `([0-9]{1,3}\.){3}` — tres grupos de 1-3 dígitos + punto (los primeros 3 octetos)
- `[0-9]{1,3}` — último octeto
- `$` — fin del string

`[^:]` es una **clase de caracteres negada**: cualquier carácter excepto `:`.

---

### `${BASH_SOURCE[0]}` — revisión del patrón modular

```bash
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    # Código del main
fi
```

Este patrón es fundamental para construir **librerías Bash**. Puedes tener un archivo con funciones como `validFormat()`, `parserFlag()`, etc., y usarlo de dos maneras:

```bash
# Modo librería (importar funciones):
source str_ops.sh
parserFlag "admin:pass123:192.168.1.1"

# Modo script (ejecutar directamente):
./str_ops.sh -i "admin:pass123:192.168.1.1"
```

Cuando se usa `source`, el código dentro del `if [[ ... ]]` no se ejecuta. Solo las funciones quedan disponibles.

---

## El script explicado

```bash
#!/usr/bin/env bash

function validFormat(){
    local input="$1"
    local regex="^[^:]+:[^:]+:([0-9]{1,3}\.){3}[0-9]{1,3}$"
    
    if [[ "$input" =~ $regex ]]; then
        return 0   # exit code 0 = éxito
    else
        echo -e "\n${redColour}[!] Error: Formato incorrecto.${endColour}"
        exit 1     # exit termina el script completo
    fi
}

function parserFlag(){
    validFormat "$1"   # Si falla, el script termina aquí con exit 1

    declare -A data
    data["Input"]="$1"
    
    # Extracción de campos usando expansión de parámetros:
    data["Usuario"]="${1%%:*}"
    # %%:* → elimina el sufijo más largo que empieza con ':'
    # "Admin:pass:ip" → "Admin"
    
    data["IP"]="${1##*:}"
    # ##*: → elimina el prefijo más largo que termina con ':'
    # "Admin:pass:192.168.1.1" → "192.168.1.1"
    
    local temp="${1#*:}"
    # #*: → elimina el prefijo más corto que termina con ':'
    # "Admin:pass:ip" → "pass:ip"
    
    data["Password"]="${temp%:*}"
    # %:* → elimina el sufijo más corto que empieza con ':'
    # "pass:ip" → "pass"

    data["Longitud"]="${#1}"
    # ${#var} → longitud del string completo
    
    data["Uppercase"]="${1^^}"
    # ^^ → convierte todo a mayúsculas, carácter por carácter
    
    data["Lowercase"]="${1,,}"
    # ,, → convierte todo a minúsculas

    echo -e "\n${blueColour}[+] Información Procesada:${endColour}\n"
    
    # Iterar sobre claves en orden específico (no el de inserción)
    for key in "Usuario" "Password" "IP" "Longitud" "Uppercase"; do
        echo -e "${greenColour}[>] ${key}:${endColour} ${grayColour}${data[$key]}${endColour}"
    done
    
    echo -e "\n${yellowColour}[*] Formato Visual:${endColour} ${purpleColour}${data["Usuario"]}${endColour} 🔑 ${purpleColour}${data["Password"]}${endColour} 🌐 ${purpleColour}${data["IP"]}${endColour}"
}

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    declare -i parameter_counter=0
    tput civis

    while getopts "i:h" args; do
        case $args in
            i) flag="${OPTARG}"; let parameter_counter+=1 ;;
            h) helpPanel; tput cnorm; exit 0 ;;
            *) helpPanel; tput cnorm; exit 1 ;;
        esac
    done

    if [ $parameter_counter -eq 1 ]; then
        parserFlag "$flag"
        tput cnorm
    else
        helpPanel
        tput cnorm
    fi
fi
```

---

## Tabla de referencia rápida

| Operación               | Sintaxis            | Ejemplo con `str="Admin:pass:1.2.3.4"` |
|-------------------------|---------------------|----------------------------------------|
| Longitud                | `${#str}`           | `17`                                   |
| Todo antes del 1er `:`  | `${str%%:*}`        | `Admin`                                |
| Todo después del último `:` | `${str##*:}`    | `1.2.3.4`                              |
| Quitar prefijo (lazy)   | `${str#*:}`         | `pass:1.2.3.4`                         |
| Quitar sufijo (lazy)    | `${str%:*}`         | `Admin:pass`                           |
| Mayúsculas              | `${str^^}`          | `ADMIN:PASS:1.2.3.4`                   |
| Minúsculas              | `${str,,}`          | `admin:pass:1.2.3.4`                   |
| Reemplazar todos `:`    | `${str//:/→}`       | `Admin→pass→1.2.3.4`                   |
| Substring               | `${str:0:5}`        | `Admin`                                |

---

## Resultado esperado

```
[+] Información Procesada:

[>] Usuario:   Admin
[>] Password:  P@ssw0rd
[>] IP:        192.168.1.50
[>] Longitud:  24
[>] Uppercase: ADMIN:P@SSWORD:192.168.1.50

[*] Formato Visual: Admin 🔑 P@ssw0rd 🌐 192.168.1.50
```

---

## Notas técnicas

- La expansión de parámetros no crea procesos — es puro in-memory en el intérprete
- El patrón en `##`, `%%`, `#`, `%` es globbing, no regex — `*` significa "cualquier cosa"
- `declare -A` requiere Bash 4.0+. Verificar con `echo $BASH_VERSION`
- Los arrays asociativos no tienen orden de iteración garantizado
- `${var: -3}` (con espacio antes del `-`) extrae los últimos 3 caracteres. Sin espacio, `-3` se interpreta como argumento de longitud.
