# Ejercicio 005 - Manipulación de Strings en Bash

## Nivel

Intermedio

---

## Enunciado

Crear un script `str_ops.sh` que reciba un string como input y realice múltiples operaciones usando únicamente **expansión de variables en Bash**.

---

## Objetivo

* Dominar manipulación de strings sin herramientas externas
* Procesar output de forma eficiente
* Entender expansión de parámetros en Bash
* Aplicar parsing real usado en pentesting

---

## Concepto

### Expansión de parámetros

Bash permite transformar strings sin crear procesos externos:

```bash
${variable}
```

Esto se ejecuta directamente en el shell → más rápido que usar `cut`, `awk`, `sed`.

---

### Longitud de string

```bash
${#var}
```

Devuelve número de caracteres.

---

### Substrings

```bash
${var:offset:length}
```

Ejemplo:

```bash
${var:5:5}
```

* `offset` → posición inicial (base 0)
* `length` → cantidad de caracteres

---

### Uppercase / Lowercase

```bash
${var^^}   # mayúsculas
${var,,}   # minúsculas
```

Internamente Bash aplica transformaciones sobre cada carácter.

---

### Reemplazo

```bash
${var//pattern/replacement}
```

* `//` → reemplazo global
* `/` → solo primera coincidencia

Ejemplo:

```bash
${var//:/ → }
```

---

### Eliminación de prefijos y sufijos

#### Prefijo

```bash
${var#pattern}    # más corto
${var##pattern}   # más largo
```

#### Sufijo

```bash
${var%pattern}    # más corto
${var%%pattern}   # más largo
```

---

### Ejemplos aplicados

```bash
var="Admin:Password123:192.168.1.50"
```

#### Username

```bash
${var%%:*}
```

Elimina desde el primer `:` hacia la derecha.

---

#### IP

```bash
${var##*:}
```

Elimina todo hasta el último `:`.

---

### Cómo funciona internamente

* Bash no usa regex aquí, usa **pattern matching (globbing)**
* `*` → cualquier secuencia de caracteres
* Operaciones ocurren en memoria
* No hay fork → alta eficiencia

---

## Conceptos clave

* Expansión de parámetros
* Parsing sin procesos externos
* Globbing vs regex
* Manipulación eficiente de strings

---

## Solución

```bash
#!/bin/bash

# Colores
green="\033[0;32m"
yellow="\033[1;33m"
blue="\033[0;34m"
red="\033[0;31m"
reset="\033[0m"

# Ctrl+C
function ctrl_c() {
    echo -e "\n${red}[*] Saliendo...${reset}"
    tput cnorm
    exit 1
}

trap ctrl_c INT
tput civis

function helpPanel() {
    echo -e "${yellow}Uso:${reset} $0 -i <string>"
}

# Flags
while getopts "i:h" opt; do
    case $opt in
        i) input="$OPTARG" ;;
        h) helpPanel; exit 0 ;;
        *) helpPanel; exit 1 ;;
    esac
done

# Validación
if [[ -z "$input" ]]; then
    helpPanel
    exit 1
fi

echo -e "${blue}[*] Input:${reset} $input"

# Operaciones
echo -e "${green}[+] Longitud:${reset} ${#input}"
echo -e "${green}[+] Uppercase:${reset} ${input^^}"
echo -e "${green}[+] Lowercase:${reset} ${input,,}"

# Parsing
username="${input%%:*}"
ip="${input##*:}"
replaced="${input//:/ → }"

echo -e "${green}[+] Username:${reset} $username"
echo -e "${green}[+] IP:${reset} $ip"
echo -e "${green}[+] Reemplazo:${reset} $replaced"

tput cnorm
```

---

## Explicación

1. Se recibe input con `getopts`
2. Se valida que exista
3. Se aplican transformaciones usando expansión de Bash
4. Se evita uso de herramientas externas
5. Se imprimen resultados

---

## Notas técnicas

* Expansión de parámetros es más rápida que `cut/awk/sed`
* Usa globbing, no regex
* `${var%%pattern}` elimina la coincidencia más larga
* `${var##pattern}` elimina desde el inicio hasta la coincidencia más larga
* Ideal para parsing en scripts de pentesting

---

## Resultado esperado

```text
[*] Input: Admin:Password123:192.168.1.50

[+] Longitud: 33
[+] Uppercase: ADMIN:PASSWORD123:192.168.1.50
[+] Lowercase: admin:password123:192.168.1.50
[+] Username: Admin
[+] IP: 192.168.1.50
[+] Reemplazo: Admin → Password123 → 192.168.1.50
```

