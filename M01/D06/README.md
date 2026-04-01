# Ejercicio 006 - Parsing de /etc/passwd con IFS y read

## Nivel

Intermedio - Avanzado

---

## Enunciado

Crear un script `passwd_parser.sh` que procese el archivo `/etc/passwd` utilizando `IFS`, `read` y arrays.

---

## Objetivo

* Leer archivos línea por línea de forma eficiente
* Parsear datos estructurados
* Usar `IFS` correctamente
* Aplicar lógica condicional sobre campos
* Simular parsing real usado en pentesting

---

## Concepto

### `/etc/passwd`

Archivo que contiene información de usuarios.

Formato:

```text
usuario:x:UID:GID:descripcion:home:shell
```

Cada campo está separado por `:`.

---

### IFS (Internal Field Separator)

Define cómo Bash separa campos.

```bash
IFS=':'
```

Por defecto:

* espacio
* tab
* newline

Cambiarlo permite parsear estructuras como `/etc/passwd`.

---

### `read`

Lee input y lo asigna a variables.

```bash
read -r var1 var2 var3
```

---

### Flags importantes de `read`

```bash
read -r      # raw (no interpreta \)
read -a arr  # guarda en array
read -p      # prompt
read -s      # silencioso
read -t 5    # timeout
```

---

### Lectura de archivos línea por línea

```bash
while read -r line; do
```

#### Cómo funciona

* `read` consume stdin
* cada iteración procesa una línea
* no crea procesos externos

Forma correcta:

```bash
while IFS=':' read -r a b c d e f g; do
```

---

### Parsing con IFS + read

```bash
IFS=':' read -r user pass uid gid desc home shell <<< "$line"
```

Divide la línea directamente en variables.

---

### Arrays con `read -a`

```bash
IFS=':' read -r -a campos <<< "$line"
```

Permite acceso indexado:

```bash
${campos[0]}
${campos[-1]}
${#campos[@]}
```

---

### Expansión para extraer binarios

```bash
${shell##*/}
```

Elimina la ruta y deja solo:

```text
/bin/bash → bash
```

---

### Comparaciones numéricas

```bash
(( uid >= 1000 && uid <= 65534 ))
```

* Evaluación aritmética interna
* No crea procesos

---

### Filtrado de shells válidas

Se excluyen:

* `nologin`
* `false`

---

## Conceptos clave

* Parsing de archivos del sistema
* Separación de campos con IFS
* Lectura eficiente sin procesos externos
* Uso de arrays y expansión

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

# Ctrl+C y salida limpia
function cleanup() {
    tput cnorm
}
trap cleanup EXIT INT

tput civis

function helpPanel() {
    echo -e "${yellow}Uso:${reset} $0 [opciones]"
    echo -e "${yellow}-u <usuario>${reset} Buscar usuario"
    echo -e "${yellow}-s${reset} Usuarios con shell válida"
    echo -e "${yellow}-i${reset} Usuarios reales (UID 1000-65534)"
    echo -e "${yellow}-h${reset} Ayuda"
}

function parseUser() {
    local target="$1"

    while IFS=':' read -r user pass uid gid desc home shell; do
        if [[ "$user" == "$target" ]]; then
            echo -e "${green}Usuario  :${reset} $user"
            echo -e "${green}Password :${reset} $pass"
            echo -e "${green}UID      :${reset} $uid"
            echo -e "${green}GID      :${reset} $gid"
            echo -e "${green}Desc     :${reset} $desc"
            echo -e "${green}Home     :${reset} $home"
            echo -e "${green}Shell    :${reset} $shell"
        fi
    done < /etc/passwd
}

function validShells() {
    while IFS=':' read -r user pass uid gid desc home shell; do
        bin="${shell##*/}"
        if [[ "$bin" != "nologin" && "$bin" != "false" ]]; then
            echo "$user"
        fi
    done < /etc/passwd
}

function realUsers() {
    while IFS=':' read -r user pass uid gid desc home shell; do
        if (( uid >= 1000 && uid <= 65534 )); then
            echo "$user ($uid)"
        fi
    done < /etc/passwd
}

# Flags
while getopts "u:sih" opt; do
    case $opt in
        u) parseUser "$OPTARG" ;;
        s) validShells ;;
        i) realUsers ;;
        h) helpPanel ;;
        *) helpPanel ;;
    esac
done
```

---

## Explicación

1. Se usa `while read` para leer `/etc/passwd`
2. `IFS=':'` separa campos automáticamente
3. Cada línea se asigna a variables
4. Se aplican filtros según flag
5. Se usan comparaciones numéricas para UID
6. Se usa expansión para analizar shells

---

## Notas técnicas

* `while read` es más eficiente que usar `cat | while`
* `IFS` solo afecta la línea actual si se usa inline
* `${var##*/}` es clave para parsing de rutas
* `read -r` evita problemas con backslashes
* `/etc/passwd` puede estar respaldado por NSS (no siempre local)

---

## Resultado esperado

```text
Usuario  : root
Password : x
UID      : 0
GID      : 0
Desc     : root
Home     : /root
Shell    : /bin/bash
```
  
