# Ejercicio 003 — Enumeración del Sistema

**Nivel:** Intermedio  
**Script:** `enum_sys.sh`

---

## Enunciado

Crear un script modular que enumere información del sistema operativo, kernel, usuario actual, usuarios válidos y puertos en escucha. Introducción a funciones modulares, `source`, `mapfile` y comandos de inspección del sistema.

---

## Teoría

### ¿Qué es la enumeración y por qué importa?

En un contexto ofensivo, la enumeración es el proceso de recolectar información sobre el sistema objetivo **antes** de intentar cualquier escalación o movimiento lateral. No se puede atacar lo que no se conoce.

La enumeración local (cuando ya tienes acceso a un shell) busca responder:
- ¿Qué sistema operativo y versión de kernel estoy ejecutando?
- ¿Qué usuario soy? ¿A qué grupos pertenezco?
- ¿Qué otros usuarios existen en el sistema?
- ¿Qué servicios están corriendo? ¿Qué puertos escuchan?
- ¿Hay servicios mal configurados o corriendo como root?

Esta fase alimenta directamente la búsqueda de vulnerabilidades conocidas, configuraciones débiles y vectores de escalación.

---

### `/etc/os-release` — identificación de la distro

`/etc/os-release` es un archivo estándar definido por **freedesktop.org** (FDO) y adoptado por prácticamente todas las distribuciones modernas. Contiene pares `VARIABLE=valor` en formato shell-compatible.

```bash
source /etc/os-release
echo "$PRETTY_NAME"   # Ej: "Kali GNU/Linux"
echo "$ID"            # Ej: "kali"
echo "$VERSION_ID"    # Ej: "2024.1"
```

**`source` (o el punto `.`):**

```bash
source /etc/os-release
# equivalente a:
. /etc/os-release
```

`source` ejecuta el archivo especificado **en el contexto del shell actual**, no en un subshell. Esto significa:
- Las variables definidas en el archivo quedan disponibles en el script actual
- No se crea un proceso hijo (`fork()` no ocurre)
- Los cambios a variables, funciones o el entorno son permanentes en el proceso actual

Comparación:
```bash
source archivo.sh   # Las variables de archivo.sh quedan en el shell actual
bash archivo.sh     # Las variables quedan en el subshell, el padre no las ve
```

---

### `uname` — información del kernel

```bash
uname -o    # Sistema operativo: GNU/Linux
uname -r    # Versión del kernel: 6.8.0-kali3-amd64
uname -m    # Arquitectura: x86_64
uname -a    # Todo junto
```

`uname` llama a la syscall `uname()` del kernel, que devuelve la estructura `utsname`:

```c
struct utsname {
    char sysname[];    // "Linux"
    char nodename[];   // hostname
    char release[];    // versión del kernel
    char version[];    // fecha de compilación
    char machine[];    // arquitectura
};
```

Es información que el kernel tiene internamente sobre sí mismo. No lee archivos de disco, consulta directamente al kernel en memoria.

La versión del kernel es crítica en pentesting porque:
- Permite buscar CVEs específicos para esa versión
- Indica si hay exploits de escalación de privilegios disponibles (ej: Dirty COW, DirtyPipe)

---

### `getent` — consultar bases de datos del sistema

```bash
getent group | grep "${user}$"
```

`getent` (get entries) consulta las bases de datos de **NSS (Name Service Switch)**. NSS es el mecanismo que abstrae de dónde vienen los datos de usuarios, grupos, hosts, etc.

En `/etc/nsswitch.conf` se define el orden de búsqueda:

```
passwd:     files systemd
group:      files systemd
shadow:     files
hosts:      files dns
```

Cuando consultas con `getent group`, buscará en:
1. `/etc/group` (archivo local)
2. LDAP, NIS, o el sistema de nombres configurado (si aplica)

Diferencia con `cat /etc/group`:
- `cat /etc/group` solo lee el archivo local
- `getent group` consulta todas las fuentes configuradas en NSS

En entornos corporativos con Active Directory o LDAP, `getent` mostrará grupos y usuarios que no existen en `/etc/group` local.

---

### `mapfile` — leer output a un array

```bash
mapfile -t usuarios_validos < <(grep "sh$" /etc/passwd | cut -d':' -f1)
```

`mapfile` (también llamado `readarray`) lee líneas de stdin y las almacena en un array Bash. La opción `-t` elimina el newline al final de cada elemento.

Sin `mapfile`, tendrías que hacer:

```bash
while IFS= read -r line; do
    array+=("$line")
done < <(comando)
```

`mapfile` hace exactamente eso pero en un builtin optimizado.

**Process substitution `< <(...)`:**

```bash
mapfile -t array < <(comando)
```

`<(comando)` crea un **file descriptor temporal** (usando `/dev/fd/N` o `/proc/self/fd/N`). El kernel crea un pipe, el subshell escribe en él, y el proceso padre lee desde ese file descriptor. Todo sin crear archivos temporales en disco.

La diferencia con el pipe normal es crucial:

```bash
# Con pipe: el while corre en subshell, las variables no llegan al padre
comando | while read line; do array+=("$line"); done
# $array estará vacío después de este bloque

# Con process substitution: el while corre en el shell padre
while read line; do array+=("$line"); done < <(comando)
# $array tiene los valores correctamente
```

---

### `/etc/passwd` — estructura y uso en enumeración

Formato:

```
usuario:password:UID:GID:GECOS:home:shell
```

Cada campo separado por `:`:
1. **usuario** — nombre de login
2. **password** — `x` significa que la contraseña real está en `/etc/shadow`
3. **UID** — User ID numérico
4. **GID** — Group ID primario
5. **GECOS** — información del usuario (nombre completo, etc.)
6. **home** — directorio home
7. **shell** — shell de login

Para identificar usuarios con acceso interactivo:

```bash
grep "sh$" /etc/passwd
# Busca líneas que terminan en "sh" — bash, zsh, fish, dash, etc.
```

Usuarios con shells como `/usr/sbin/nologin` o `/bin/false` no pueden iniciar sesión interactiva. Estas cuentas son para servicios del sistema.

---

### `ss` — socket statistics

```bash
ss -tulnp
```

`ss` reemplaza a `netstat`. Obtiene información directamente del kernel a través de **netlink sockets** (una interfaz de comunicación kernel-usuario específica de Linux).

| Flag | Significado                                          |
|------|------------------------------------------------------|
| `-t` | TCP                                                  |
| `-u` | UDP                                                  |
| `-l` | solo sockets en estado LISTEN                        |
| `-n` | numérico (no resolver nombres/servicios)             |
| `-p` | mostrar proceso asociado (requiere root para todos)  |

La columna `Local Address:Port` muestra en qué interfaz y puerto escucha el servicio:
- `0.0.0.0:80` → escucha en todas las interfaces
- `127.0.0.1:3306` → solo localhost (MySQL local típicamente)
- `:::443` → IPv6, todas las interfaces

Para extraer solo los puertos:

```bash
ss -tulnp | awk '{split($5,a,":"); print a[length(a)]}' | sed -n '2,$p' | uniq -u
```

- `awk '{split($5,a,":"); print a[length(a)]}'` → divide el campo 5 por `:` y toma el último elemento
- `sed -n '2,$p'` → elimina la primera línea (cabecera)
- `uniq -u` → muestra solo líneas únicas (sin duplicados)

---

## El script explicado

```bash
#!/usr/bin/env bash

# Las variables de colores se definen en scope global.
# Son strings con secuencias ANSI. No son constantes del sistema,
# son solo variables locales de este proceso Bash.

source /etc/os-release
# Ejecuta /etc/os-release en el contexto actual.
# Después de esto, $ID, $PRETTY_NAME, $VERSION_ID etc. están disponibles.

# Variables capturadas en el momento de carga del script:
sistema=$(uname -o)          # syscall al kernel, devuelve "GNU/Linux"
kernel_version=$(uname -r)   # versión del kernel compilado
arquitectura=$(uname -m)     # "x86_64", "aarch64", etc.
distribucion=$ID             # variable de /etc/os-release
user=$USER                   # variable de entorno heredada del entorno de login
grupos_user=$(getent group | grep "${user}$" | cut -d':' -f1)
# getent group → lista todos los grupos de todas las fuentes NSS
# grep "${user}$" → líneas donde el usuario aparece al FINAL ($ ancla el fin)
# cut -d':' -f1 → primer campo = nombre del grupo

# Cargar usuarios en array:
mapfile -t usuarios_validos < <(grep "sh$" /etc/passwd | cut -d':' -f1)
# grep "sh$" filtra usuarios con shells interactivas
# cut -d':' -f1 extrae solo el nombre de usuario
# mapfile -t carga línea por línea en el array, sin newlines

# Cargar puertos en array:
mapfile -t puertos < <(ss -tulnp | awk '{split($5,a,":"); print a[length(a)]}' | sed -n '2,$p' | uniq -u)

trap ctrl_c INT QUIT
# SIGINT = Ctrl+C, SIGQUIT = Ctrl+\
# Ambas señales serán interceptadas por ctrl_c

tput civis   # Ocultar cursor

function ctrl_c(){
    echo -ne "${yellowColour}[${endColour}${purpleColour}*${endColour}${yellowColour}]${endColour} ${grayColour}Exiting...${endColour}"
    tput cnorm
    exit 1
}

function kernelInfo(){
    echo -ne "\n${yellowColour}SISTEMA${endColour}${grayColour}:${endColour}${purpleColour}${sistema}${endColour}"
    echo -ne "\n${yellowColour}VERSION DEL KERNEL${endColour}${grayColour}:${endColour}${purpleColour}${kernel_version}${endColour}"
    echo -ne "\n${yellowColour}ARQUITECTURA${endColour}${grayColour}:${endColour}${purpleColour}${arquitectura}${endColour}"
    # echo -ne: -n no agrega newline al final, -e interpreta escapes ANSI
}

function validUsers(){
    local old_ifs=$IFS    # Guardar IFS original
    IFS=','               # Cambiar IFS a coma
    echo -ne "\n${yellowColour}USUARIOS VALIDOS${endColour}${grayColour}:${endColour}${purpleColour}${usuarios_validos[*]}${endColour}\n"
    # Con IFS=',', ${array[*]} une los elementos con coma
    # ${array[@]} siempre separa por espacios independientemente de IFS
    IFS=${old_ifs}        # Restaurar IFS
}

function GetSystemInfo(){
    kernelInfo
    distroInfo
    userInfo
    validUsers
    openPorts
}

if [[ "${BASH_SOURCE}" == "${0}" ]]; then
    # BASH_SOURCE sin índice equivale a ${BASH_SOURCE[0]}
    declare -i parameter_counter=0
    
    while getopts "eh" args; do
        case $args in
            e) GetSystemInfo; ((parameter_counter++)) ;;
            h) helpPanel; exit 0 ;;
            *) helpPanel; exit 1 ;;
        esac
    done

    if [[ $parameter_counter -eq 0 ]]; then
        helpPanel
    fi
    tput cnorm
fi
```

---

## Resultado esperado

```
SISTEMA: GNU/Linux
VERSION DEL KERNEL: 6.8.0-kali3-amd64
ARQUITECTURA: x86_64
DISTRIBUCION: kali
USER: kali | GRUPOS: kali,sudo,cdrom,...
USUARIOS VALIDOS: root,kali
PUERTOS EN LISTENING: 22,80,443
```

---

## Notas técnicas

- `source` ejecuta en el shell actual, no crea subshell — los cambios son permanentes en el proceso
- `mapfile` es más eficiente que construir arrays con loops manuales
- `< <(cmd)` (process substitution) es necesario cuando el comando que alimenta `mapfile` debe correr en subshell pero las variables deben quedar en el padre
- `getent` es más completo que leer `/etc/passwd` directamente en entornos con NSS/LDAP
- `ss` usa netlink sockets para obtener info del kernel — más eficiente que `netstat` que lee `/proc/net/`
- `${array[*]}` con `IFS` modificado es el mecanismo para unir arrays con separadores personalizados
