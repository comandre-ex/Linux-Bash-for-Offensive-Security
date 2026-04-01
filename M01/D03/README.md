# Ejercicio 003 - Enumeración del Sistema

## Nivel

Intermedio

---

## Enunciado

Crear un script `enum_sys.sh` que permita enumerar información del sistema mediante flags:

* `-e` → ejecutar enumeración completa
* `-h` → mostrar panel de ayuda

El script debe modularizar la información en funciones.

---

## Objetivo

* Automatizar tareas de reconocimiento
* Usar múltiples fuentes del sistema
* Implementar flags con `getopts`
* Manejar señales y estado de terminal
* Estructurar scripts modulares

---

## Concepto

### Enumeración en Linux

La enumeración consiste en recolectar información del sistema para:

* Identificar superficie de ataque
* Detectar configuraciones
* Obtener contexto del entorno

Es una fase crítica en pentesting.

---

### `/etc/os-release`

Archivo estándar para identificar la distribución.

```bash
source /etc/os-release
echo "$PRETTY_NAME"
```

#### Cómo funciona

* `source` ejecuta el archivo en el contexto actual
* Las variables quedan disponibles en el script
* No crea subshell → modifica el entorno actual

---

### `ss` (socket statistics)

Reemplazo moderno de `netstat`.

```bash
ss -tulnp
```

#### Internamente

* Consulta información vía netlink (kernel)
* No depende de `/proc/net` directamente como netstat
* Más rápido y eficiente

---

### Filtrado de usuarios válidos

```bash
grep -vE "nologin|false" /etc/passwd | cut -d: -f1
```

#### Lógica

* Excluir shells inválidas
* Obtener solo usuarios interactivos

---

### `getopts` (flags)

```bash
while getopts "eh" opt; do
```

Permite parsear argumentos estilo herramientas reales.

---

### Señales y `trap`

```bash
trap ctrl_c INT
```

#### Señal `INT`

* Generada por `Ctrl+C`
* Enviada al proceso por el kernel

Permite interceptar interrupciones y ejecutar limpieza.

---

### `tput`

Controla la terminal.

```bash
tput civis   # ocultar cursor
tput cnorm   # restaurar cursor
```

Internamente usa terminfo para interactuar con la terminal.

---

## Conceptos clave

* Enumeración de sistema
* Parsing de archivos críticos
* Interacción con kernel (netlink)
* Señales UNIX
* Scripts modulares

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

# Ctrl+C
function ctrl_c() {
    echo -e "\n${red}[*] Saliendo...${reset}"
    tput cnorm
    exit 1
}

trap ctrl_c INT

# Ocultar cursor
tput civis

# Funciones
function kernelInfo() {
    echo -e "${blue}[*] Kernel:${reset}"
    /usr/bin/uname -a
}

function distroInfo() {
    echo -e "${blue}[*] Distro:${reset}"
    source /etc/os-release
    echo "$PRETTY_NAME"
}

function userInfo() {
    echo -e "${blue}[*] Usuario:${reset}"
    /usr/bin/id
}

function validUsers() {
    echo -e "${blue}[*] Usuarios válidos:${reset}"
    /usr/bin/grep -vE "nologin|false" /etc/passwd | /usr/bin/cut -d: -f1
}

function openPorts() {
    echo -e "${blue}[*] Puertos abiertos:${reset}"
    /usr/bin/ss -tulnp 2>/dev/null
}

function helpPanel() {
    echo -e "${yellow}Uso:${reset} $0 -e"
    echo -e "${yellow}-e${reset} Ejecutar enumeración"
    echo -e "${yellow}-h${reset} Mostrar ayuda"
}

# Flags
while getopts "eh" opt; do
    case $opt in
        e)
            kernelInfo
            distroInfo
            userInfo
            validUsers
            openPorts
            ;;
        h)
            helpPanel
            ;;
        *)
            helpPanel
            ;;
    esac
done

# Restaurar cursor
tput cnorm
```

---

## Explicación

1. Se define manejo de señal `INT` con `trap`
2. Se oculta el cursor con `tput`
3. Se crean funciones modulares para cada tipo de información
4. Se usan rutas absolutas para evitar manipulación de `$PATH`
5. `getopts` controla el flujo del script
6. Se restaura el estado de la terminal al finalizar

---

## Notas técnicas

* `source` modifica el entorno actual (no subshell)
* `ss` usa netlink (kernel space → user space)
* `/etc/passwd` sigue siendo fuente base de usuarios
* `trap` intercepta señales del kernel
* `tput` depende de `TERM` y terminfo
* Redirección `2>/dev/null` oculta errores (stderr)

---

## Resultado esperado

```text
[*] Kernel:
Linux kali 6.x.x x86_64 GNU/Linux

[*] Distro:
Kali GNU/Linux

[*] Usuario:
uid=1000(kali) gid=1000(kali)

[*] Usuarios válidos:
root
kali

[*] Puertos abiertos:
tcp LISTEN ...
```

