# Ejercicio 004 - Scope Manager

## Nivel

Intermedio

---

## Enunciado

Crear un script `scope.sh` que permita gestionar un conjunto de targets (IPs) en memoria mediante diferentes flags.

---

## Objetivo

* Manejo de arrays en Bash
* Uso de aritmética interna
* Búsqueda y manipulación de datos
* Construcción de herramientas prácticas
* Uso de `getopts` en escenarios reales

---

## Concepto

### Arrays en Bash

```bash
declare -a targets
```

#### ¿Qué es?

Un array indexado que permite almacenar múltiples valores en memoria.

#### Acceso

```bash
targets[0]="192.168.1.1"
echo "${targets[0]}"
```

#### Todos los elementos

```bash
echo "${targets[@]}"
```

#### Longitud

```bash
echo "${#targets[@]}"
```

---

### Aritmética en Bash

```bash
$(( expresión ))
(( expresión ))
```

Ejemplo:

```bash
echo $(( 2 ** 8 ))   # 256
```

#### Internamente

* Bash usa aritmética entera
* No soporta floats nativamente
* Evaluación ocurre en el shell (no crea procesos)

---

### Manipulación de strings

```bash
${#variable}
```

Obtiene la longitud de un string.

Ejemplo:

```bash
ip="192.168.1.1"
echo "${#ip}"
```

---

### Iteración sobre arrays

```bash
for ip in "${targets[@]}"; do
```

#### Importante

* `"${targets[@]}"` preserva espacios correctamente
* Sin comillas → word splitting

---

### Búsqueda en arrays

No existe función nativa → se implementa manualmente:

```bash
for ip in "${targets[@]}"; do
    if [[ "$ip" == "$target" ]]; then
```

---

### `getopts`

Permite manejar flags:

```bash
while getopts "a:lcsh" opt; do
```

* `a:` → requiere argumento
* `l`, `c`, `s`, `h` → flags simples

---

### Señales y terminal

```bash
trap ctrl_c INT
tput civis
tput cnorm
```

Control de interrupciones y estado visual.

---

## Conceptos clave

* Arrays en memoria
* Iteración y búsqueda
* Aritmética interna
* Construcción de herramientas CLI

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

# Array global
declare -a targets

# Ctrl+C
function ctrl_c() {
    echo -e "\n${red}[*] Saliendo...${reset}"
    tput cnorm
    exit 1
}

trap ctrl_c INT
tput civis

# Funciones

function addTarget() {
    local ip="$1"
    targets+=("$ip")
    echo -e "${green}[+] IP agregada: $ip (${#ip} caracteres)${reset}"
}

function listTargets() {
    echo -e "${blue}[*] Targets en scope:${reset}"
    for i in "${!targets[@]}"; do
        echo -e "${yellow}[$i]${reset} ${targets[$i]}"
    done
}

function countTargets() {
    total=${#targets[@]}
    echo -e "${green}[+] Total de IPs en scope: $total${reset}"
}

function searchTarget() {
    local target="$1"
    found=0

    for ip in "${targets[@]}"; do
        if [[ "$ip" == "$target" ]]; then
            echo -e "${green}[+] IP encontrada: $target${reset}"
            found=1
        fi
    done

    if [[ $found -eq 0 ]]; then
        echo -e "${red}[-] IP no encontrada: $target${reset}"
    fi
}

function helpPanel() {
    echo -e "${yellow}Uso:${reset} $0 [opciones]"
    echo -e "${yellow}-a <IP>${reset} Agregar IP al scope"
    echo -e "${yellow}-l${reset} Listar targets"
    echo -e "${yellow}-c${reset} Contar targets"
    echo -e "${yellow}-s <IP>${reset} Buscar IP"
    echo -e "${yellow}-h${reset} Ayuda"
}

# Flags
while getopts "a:lcs:h" opt; do
    case $opt in
        a) addTarget "$OPTARG" ;;
        l) listTargets ;;
        c) countTargets ;;
        s) searchTarget "$OPTARG" ;;
        h) helpPanel ;;
        *) helpPanel ;;
    esac
done

tput cnorm
```

---

## Explicación

1. Se define un array global `targets`
2. Se agregan IPs dinámicamente con `+=`
3. Se listan con índice usando `${!targets[@]}`
4. Se cuenta con `${#targets[@]}`
5. Se busca iterando manualmente
6. Se usa `getopts` para controlar flujo
7. Se manejan señales con `trap`

---

## Notas técnicas

* Los arrays en Bash no son persistentes (memoria del proceso)
* `+=` añade elementos sin sobrescribir
* `${!array[@]}` devuelve índices
* `${#array[@]}` devuelve tamaño
* `(( ))` es más eficiente que `$(( ))` en operaciones internas
* `getopts` procesa flags en orden secuencial

---

## Resultado esperado

```text
[+] IP agregada: 192.168.1.1 (11 caracteres)

[*] Targets en scope:
[0] 192.168.1.1

[+] Total de IPs en scope: 1

[+] IP encontrada: 192.168.1.1
```

