# Ejercicio 002 — Argumentos, Validación y Expresiones Regulares

**Nivel:** Básico — Intermedio  
**Script:** `target.sh`

---

## Enunciado

Crear un script que reciba una dirección IP como argumento, valide su formato y sus valores, y muestre el resultado. Introducción a `getopts`, regex en Bash y control de flujo basado en validación.

---

## Teoría

### Cómo Bash maneja los argumentos

Cuando ejecutas:

```bash
./script.sh -t 192.168.1.1
```

El kernel llama a `execve()` con el siguiente array de argumentos (argv):

```
argv[0] = "./script.sh"
argv[1] = "-t"
argv[2] = "192.168.1.1"
```

Bash recibe estos argumentos y los expone como **parámetros posicionales**:

| Variable | Contenido                                  |
|----------|--------------------------------------------|
| `$0`     | Nombre del script (`./script.sh`)          |
| `$1`     | Primer argumento (`-t`)                    |
| `$2`     | Segundo argumento (`192.168.1.1`)          |
| `$#`     | Número de argumentos (`2`)                 |
| `$@`     | Todos los argumentos como lista separada   |
| `$*`     | Todos los argumentos como un string único  |

Diferencia entre `$@` y `$*`:

```bash
set -- "uno dos" "tres"

for i in "$@"; do echo "$i"; done
# uno dos
# tres         ← preserva los espacios internos

for i in "$*"; do echo "$i"; done
# uno dos tres ← los une con el primer carácter de $IFS
```

Siempre usa `"$@"` cuando quieras iterar argumentos preservando su integridad.

---

### `getopts` — parsing de flags estilo UNIX

`getopts` es un **builtin de Bash** (no es un binario externo). Su función es parsear argumentos en formato POSIX: flags de un solo carácter precedidas de `-`.

```bash
while getopts ":t:h" args; do
    case $args in
        t) target_ip=$OPTARG ;;
        h) helpPanel ;;
    esac
done
```

**Cómo funciona internamente:**

`getopts` usa una variable interna llamada `OPTIND` (option index) que empieza en 1 y avanza conforme procesa argumentos. También usa `OPTARG` para guardar el valor del argumento de un flag.

La cadena `":t:h"` define qué flags acepta:
- El `:` inicial activa el **modo silencioso**: `getopts` no imprime errores automáticamente, tú los manejas
- `t:` → el flag `-t` requiere un argumento (el `:` después de la letra)
- `h` → el flag `-h` es booleano, no necesita argumento

Cuando `getopts` encuentra un flag inválido:
- Sin `:` inicial: imprime error automáticamente y guarda `?` en la variable
- Con `:` inicial: guarda `?` en la variable y el flag inválido en `$OPTARG`, sin imprimir nada

**Variable `OPTIND`:**

```bash
while getopts "t:" opt; do ...done
shift $((OPTIND - 1))
# Después del loop, $@ contiene los argumentos no procesados por getopts
```

`shift` elimina los primeros N argumentos del array posicional. Esto es necesario si después de los flags esperas argumentos posicionales.

---

### El operador `[[ ]]` — test extendido

```bash
if [[ $# -eq 0 ]]; then
```

`[[ ]]` es una **palabra clave de Bash** (keyword), no un comando externo. Esto es importante:
- `[ ]` es un comando (sinónimo de `test`), existe como `/usr/bin/[`
- `[[ ]]` es parte del lenguaje Bash, se evalúa sin crear procesos

Ventajas de `[[ ]]` sobre `[ ]`:
- No necesita comillas alrededor de variables (maneja espacios correctamente)
- Soporta el operador `=~` para regex
- Soporta `&&` y `||` dentro sin necesidad de `-a` y `-o`
- No hace word splitting ni globbing en las variables

**Operadores de comparación numérica:**

| Operador | Significado              |
|----------|--------------------------|
| `-eq`    | igual (equal)            |
| `-ne`    | distinto (not equal)     |
| `-gt`    | mayor (greater than)     |
| `-lt`    | menor (less than)        |
| `-ge`    | mayor o igual            |
| `-le`    | menor o igual            |

---

### Expresiones regulares en Bash — ERE vs PCRE

Bash usa **ERE (Extended Regular Expressions)** implementado por la librería del sistema (glibc en Linux). No es PCRE (Perl-Compatible Regular Expressions).

Diferencias clave:

| Feature            | ERE (Bash `=~`) | PCRE (`grep -P`) |
|--------------------|-----------------|------------------|
| Lookahead `(?=...)`| ❌              | ✅               |
| `\d` para dígitos  | ❌ (usa `[0-9]`)| ✅               |
| `\K` (reset match) | ❌              | ✅               |
| `{n,m}` repetición | ✅              | ✅               |
| `\|` alternancia   | ✅              | ✅               |

El operador `=~` en Bash:
```bash
[[ "$string" =~ $regex ]]
```

**Regla crítica:** la regex no debe ir entre comillas. Si la pones entre comillas, Bash la trata como string literal y no como patrón:

```bash
regex="^[0-9]+$"
[[ "123" =~ $regex ]]    # ✅ correcto
[[ "123" =~ "$regex" ]]  # ❌ busca literalmente $regex como string
[[ "123" =~ "^[0-9]+$" ]]# ❌ busca el string literal ^[0-9]+$
```

El resultado de `=~` se accede con `$BASH_REMATCH`:
- `${BASH_REMATCH[0]}` → match completo
- `${BASH_REMATCH[1]}` → primer grupo de captura `(...)`
- `${BASH_REMATCH[2]}` → segundo grupo, etc.

---

### Regex para validar IPv4

**Versión simple (solo formato):**

```bash
regex="^([0-9]{1,3}\.){3}[0-9]{1,3}$"
```

Desglose:
- `^` → inicio del string (ancla de inicio)
- `([0-9]{1,3}\.)` → 1 a 3 dígitos seguidos de un punto literal (`\.`)
- `{3}` → repite ese grupo exactamente 3 veces
- `[0-9]{1,3}` → último octeto (sin punto)
- `$` → fin del string (ancla de fin)

**Problema:** acepta `999.999.999.999` porque solo valida el formato, no los rangos.

**Versión robusta (valida 0–255 por octeto):**

```bash
regex='^((25[0-5]|2[0-4][0-9]|1?[0-9]{1,2})\.){3}(25[0-5]|2[0-4][0-9]|1?[0-9]{1,2})$'
```

Cada octeto se valida con tres alternativas unidas por `|`:
- `25[0-5]` → cubre 250 a 255
- `2[0-4][0-9]` → cubre 200 a 249
- `1?[0-9]{1,2}` → cubre 0 a 199 (el `1?` hace al `1` opcional)

**Alternativa sin regex — validación con aritmética:**

```bash
IFS='.' read -r -a bytes <<< "$ip"
for byte in "${bytes[@]}"; do
    if ((byte > 255)); then
        echo "Octeto inválido"
    fi
done
```

Este enfoque es más legible y más fácil de mantener. Separa los octetos con `IFS='.'`, los mete en un array y valida cada uno con aritmética entera.

---

### `tput` — control de la terminal

```bash
tput civis   # cursor invisible
tput cnorm   # cursor normal
tput clear   # limpiar pantalla
tput bold    # texto en negrita
tput sgr0    # reset de atributos
```

`tput` consulta la base de datos **terminfo** para obtener las secuencias de escape correctas según el tipo de terminal (`$TERM`). Es más portable que hardcodear secuencias ANSI directamente.

---

### Señales UNIX y `trap`

```bash
trap ctrl_c INT
```

Las señales son **notificaciones asíncronas** que el kernel envía a los procesos. `SIGINT` (señal 2) se genera cuando el usuario presiona `Ctrl+C`. El kernel la envía al proceso (o al grupo de procesos del foreground).

`trap` registra un **handler** en Bash: cuando Bash recibe la señal especificada, ejecuta el comando indicado en lugar del comportamiento por defecto.

Señales más usadas en scripting:

| Señal    | Número | Cuándo se genera                       |
|----------|--------|----------------------------------------|
| `SIGINT` | 2      | Ctrl+C                                 |
| `SIGTERM`| 15     | Terminación normal (`kill PID`)        |
| `SIGQUIT`| 3      | Ctrl+\ (termina con core dump)         |
| `SIGKILL`| 9      | Kill forzado, no se puede interceptar  |
| `SIGHUP` | 1      | Terminal cerrada o reconexión          |
| `EXIT`   | —      | Pseudo-señal: cualquier salida del script |

El `trap EXIT` es especialmente útil para limpieza garantizada:

```bash
trap 'tput cnorm' EXIT
# tput cnorm se ejecutará SIEMPRE que el script termine,
# sin importar si fue por error, exit normal o señal
```

---

## El script explicado

```bash
#!/usr/bin/env bash

# Colores ANSI — son strings con secuencias de escape
# La terminal (emulador de terminal) los interpreta, no Bash
greenColour="\e[0;32m\033[1m"  # \e[ y \033[ son equivalentes (octal 033 = ESC)
endColour="\033[0m\e[0m"       # Reset de todos los atributos

trap ctrl_c INT   # Intercepta Ctrl+C
tput civis        # Oculta el cursor al iniciar el script

function ctrl_c(){
    printf "%bExiting...%b" "${redColour}" "${endColour}"
    # %b en printf interpreta las secuencias de escape del argumento
    # Equivale a echo -e pero de forma estándar
    tput cnorm   # Restaura el cursor antes de salir
    exit 1
}

function targetIP(){
    declare -r regex="^([0-9]{1,3}\.){3}[0-9]{1,3}$"
    # declare -r crea la variable como read-only. Cualquier intento de
    # modificarla producirá un error. Buena práctica para constantes.

    if [[ $target_ip =~ $regex ]]; then
        # Primer check: ¿tiene formato de IP?
        # Si pasa, hacemos validación de rangos (0-255) con aritmética

        IFS='.' read -r -a bytes <<< "$target_ip"
        # <<< es un here-string: redirige el string a stdin de read
        # IFS='.' hace que read use '.' como separador de campos
        # -a guarda los campos en el array 'bytes'
        # Resultado: bytes=(192 168 1 1)

        valid=true
        for byte in "${bytes[@]}"; do
            if ((byte > 255)); then
                valid=false
            fi
        done
        # (( )) evalúa aritmética entera sin crear procesos externos

        if [[ "${valid}" = true ]]; then
            printf "%bIP VALIDA%b %b:%b %b${target_ip}%b\n" \
                "${purpleColour}" "${endColour}" \
                "${yellowColour}" "${endColour}" \
                "${grayColour}" "${endColour}"
        else
            printf "%bOcteto fuera de rango.%b\n" "${redColour}" "${endColour}"
        fi
    else
        printf "%bFormato no válido.%b\n" "${redColour}" "${endColour}"
    fi
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
    declare -i parameter_counter=0
    # declare -i declara la variable como entero
    # Bash la convierte automáticamente en operaciones aritméticas

    while getopts ":t:h" args; do
        case $args in
            t) target_ip=$OPTARG; let parameter_counter+=1 ;;
            # let evalúa aritmética. Equivale a: (( parameter_counter += 1 ))
            h) helpPanel ;;
        esac
    done

    if [[ $parameter_counter -ne 1 ]]; then
        helpPanel
        tput cnorm
    else
        targetIP
        tput cnorm
    fi
fi
```

---

## Resultado esperado

```
IP VALIDA : 192.168.1.1

Octeto fuera de rango.   ← para 192.168.999.1

Formato no válido.       ← para "noesip"
```

---

## Notas técnicas

- `[[ ]]` es una keyword de Bash, no un binario — no crea procesos
- La regex en `=~` nunca debe ir entre comillas
- `IFS='.' read -ra array <<< "$string"` es el patrón estándar para split de strings
- `declare -r` protege constantes de escritura accidental
- `declare -i` hace que la variable se comporte como entero automáticamente
- `let` es equivalente a `(( ))` pero menos legible; preferir `(( ))`
- Las secuencias ANSI `\e[` y `\033[` son idénticas (`\033` es octal, `\x1b` es hex)
