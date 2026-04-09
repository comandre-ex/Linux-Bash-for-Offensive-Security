# Ejercicio 006 — Parsing de /etc/passwd: IFS, read y Arrays

**Nivel:** Intermedio — Avanzado  
**Script:** `passwd_parser.sh`

---

## Enunciado

Crear un script que procese `/etc/passwd` línea por línea usando `IFS`, `read` y aritmética de Bash. Debe permitir buscar usuarios específicos, listar usuarios reales (UID 1000-65534) y listar usuarios con shell válida.

---

## Teoría

### `/etc/passwd` — qué es y por qué importa en seguridad

`/etc/passwd` es uno de los archivos más importantes de un sistema Linux. Históricamente contenía las contraseñas (hasheadas), pero desde hace décadas las contraseñas se mueven a `/etc/shadow` (solo accesible por root). Lo que queda en `/etc/passwd` es igualmente valioso para un auditor.

Formato de cada línea:

```
usuario:x:UID:GID:GECOS:home:shell
```

Ejemplo real:

```
root:x:0:0:root:/root:/bin/bash
daemon:x:1:1:daemon:/usr/sbin:/usr/sbin/nologin
kali:x:1000:1000:,,,:/home/kali:/usr/bin/zsh
```

Información extraíble de este archivo:
- Todos los usuarios del sistema (locales) — sus nombres, UIDs y GIDs
- Qué usuarios tienen acceso interactivo (shell válida)
- Directorio home de cada usuario (posible vector de lectura si hay malas permisos)
- Estructura de UIDs: qué rangos son de sistema, cuáles de usuarios reales

El campo `x` en la contraseña significa que la contraseña real está en `/etc/shadow`. Si ves un hash directamente ahí (sistemas muy viejos o mal configurados), es un vector de ataque.

---

### IFS — Internal Field Separator

`IFS` (Internal Field Separator) es una variable especial de Bash que define los caracteres que actúan como delimitadores en:
- **Word splitting**: cuando Bash divide strings en palabras
- **`read`**: cuando divide la línea leída en variables separadas
- **`$*`**: cuando une los argumentos en un string

**Valor por defecto:**

```bash
IFS=$' \t\n'   # espacio, tab, newline
```

**Cómo cambia el comportamiento de `read`:**

```bash
# Con IFS por defecto, read divide por espacios:
echo "uno dos tres" | IFS=' ' read -r a b c
echo $a   # uno
echo $b   # dos
echo $c   # tres

# Con IFS=':', read divide por dos puntos:
echo "root:x:0:0" | IFS=':' read -r user pass uid gid
echo $user   # root
echo $uid    # 0
```

**Modificación temporal con `IFS` inline:**

```bash
# Solo afecta al comando siguiente:
IFS=':' read -r user pass uid <<< "$line"

# Afecta a todos los comandos siguientes (hasta que se restaure):
old_IFS=$IFS
IFS=':'
read -r user pass uid <<< "$line"
IFS=$old_IFS   # SIEMPRE restaurar
```

La forma más limpia y segura es la modificación inline en el mismo `while read`:

```bash
while IFS=':' read -r username password uid gid info home shell; do
    # IFS=':' solo afecta a este 'read'
    # El IFS global no se modifica
done < /etc/passwd
```

---

### `read` — anatomía completa

```bash
read [opciones] [variables...]
```

| Flag     | Descripción                                              |
|----------|----------------------------------------------------------|
| `-r`     | Raw mode: no interpreta `\` como carácter de escape      |
| `-a arr` | Lee la línea y almacena campos en el array `arr`         |
| `-d delim` | Usa `delim` como terminador en lugar de newline        |
| `-n N`   | Lee exactamente N caracteres (no espera newline)         |
| `-p "msg"` | Muestra mensaje de prompt antes de leer                |
| `-s`     | Silencioso: no hace echo de lo que se escribe (para contraseñas) |
| `-t N`   | Timeout en N segundos                                    |
| `-u FD`  | Lee del file descriptor FD en lugar de stdin             |

**Cómo `read` divide en variables:**

```bash
IFS=':' read -r a b c d e f g <<< "root:x:0:0:root:/root:/bin/bash"
# a=root, b=x, c=0, d=0, e=root, f=/root, g=/bin/bash
```

Si hay más campos que variables, el último campo absorbe todo el resto:

```bash
IFS=':' read -r a b rest <<< "uno:dos:tres:cuatro"
# a=uno, b=dos, rest=tres:cuatro
```

Si hay menos campos que variables, las sobrantes quedan vacías:

```bash
IFS=':' read -r a b c d <<< "uno:dos"
# a=uno, b=dos, c=, d=
```

**`-r` es casi siempre necesario:**

Sin `-r`, si una línea contiene `\n`, `read` lo interpreta como newline y continúa leyendo. Sin `-r`, `\t` se convierte en tab. Con `-r`, los backslashes se tratan literalmente.

---

### Here-string `<<<`

```bash
read -r line <<< "hola mundo"
```

Un **here-string** redirige el string directamente al stdin del comando. Es más eficiente que hacer `echo "string" | comando` porque no crea un subshell para el pipe.

Diferencia:

```bash
# Con pipe: 'read' corre en subshell, $line no llega al padre
echo "hola" | read -r line
echo $line   # vacío

# Con here-string: 'read' corre en el proceso actual
read -r line <<< "hola"
echo $line   # hola
```

---

### Expansión `${variable##*/}` — extraer basename

```bash
shell="/usr/bin/bash"
shell_bin="${shell##*/}"
echo $shell_bin   # bash
```

Este patrón elimina el prefijo más largo que termina en `/`. El resultado es el último componente del path — equivalente a `basename /usr/bin/bash` pero sin crear proceso externo.

Aplicación en el script: identificar si la shell del usuario es `nologin` o `false`:

```bash
local shell_bin="${shell##*/}"
if [[ "${shell_bin}" != "nologin" && "${shell_bin}" != "false" ]]; then
    # Usuario tiene shell interactiva
fi
```

Esto es más robusto que comparar el path completo porque `/usr/sbin/nologin` y `/sbin/nologin` y `/usr/bin/nologin` dan el mismo resultado: `nologin`.

---

### Aritmética `(( ))` para filtrado por UID

Los UIDs en Linux tienen convenciones:

| Rango          | Tipo de usuario                                     |
|----------------|-----------------------------------------------------|
| 0              | root                                                |
| 1–99           | Cuentas del sistema (daemon, bin, sys, etc.)        |
| 100–999        | Cuentas de servicios/aplicaciones (systemd, etc.)   |
| 1000–65533     | Usuarios reales (humanos)                           |
| 65534          | nobody (usuario especial para procesos sin privilegios) |
| 65535          | Reservado (UID_MAX en sistemas antiguos)            |

Para listar usuarios reales:

```bash
if (( uid >= 1000 && uid <= 65534 )); then
    echo "Usuario real: $username"
fi
```

`(( ))` evalúa expresiones aritméticas y devuelve exit code 0 si el resultado es verdadero (distinto de cero). En aritmética, `>=` y `<=` son operadores de comparación que devuelven 1 (verdadero) o 0 (falso). El `&&` es el AND lógico.

---

### Lectura de archivo vs pipe

```bash
# Correcto: el while corre en el proceso actual
while IFS=':' read -r user pass uid gid info home shell; do
    echo "$user"
done < /etc/passwd

# Incorrecto para variables: el while corre en subshell
cat /etc/passwd | while IFS=':' read -r user pass uid gid info home shell; do
    echo "$user"   # OK, imprime
    found=1        # Esta variable muere cuando termina el subshell del pipe
done
echo $found   # vacío — la variable no llegó al padre
```

---

## El script explicado

```bash
#!/usr/bin/env bash

declare -r file_passwd="/etc/passwd"
# declare -r: read-only. Protege la constante de modificación accidental.
# En bash, las constantes se convencional en MAYÚSCULAS o con declare -r.

function file_exists(){
    if [[ ! -f "${file_passwd}" ]]; then
        echo -e "${redColour}[!] Error: No existe ${file_passwd}${endColour}"
        exit 1
    fi
}

# -u: Buscar usuario específico
function parser_user_passwd(){
    file_exists
    local target_user="${1}"
    local found=0

    while IFS=':' read -r username password uid gid info home shell; do
    # IFS=':' solo afecta a este read — el IFS global no cambia
    # Se asignan 7 variables correspondientes a los 7 campos de /etc/passwd
    
        if [[ "${username}" == "${target_user}" ]]; then
            echo -e "\n${blueColour}Información del usuario: ${yellowColour}${username}${endColour}"
            echo -e "${purpleColour}UID:     ${endColour}${grayColour}${uid}${endColour}"
            echo -e "${purpleColour}GID:     ${endColour}${grayColour}${gid}${endColour}"
            echo -e "${purpleColour}Info:    ${endColour}${grayColour}${info}${endColour}"
            echo -e "${purpleColour}Home:    ${endColour}${grayColour}${home}${endColour}"
            echo -e "${purpleColour}Shell:   ${endColour}${grayColour}${shell}${endColour}"
            found=1; break   # break termina el while inmediatamente
        fi
    done < "${file_passwd}"
    # < "${file_passwd}" redirige el archivo al stdin del while
    # Más eficiente que: cat /etc/passwd | while read ...

    [[ $found -eq 0 ]] && echo -e "${redColour}[!] Usuario '${target_user}' no encontrado.${endColour}"
    # Operador &&: ejecuta el lado derecho solo si el lado izquierdo es verdadero (exit 0)
}

# -i: Usuarios reales usando aritmética (( ))
function list_real_users(){
    file_exists
    echo -e "\n${blueColour}Listando usuarios reales (UID 1000-65534):${endColour}"
    
    while IFS=':' read -r username password uid gid info home shell; do
        if (( uid >= 1000 && uid <= 65534 )); then
        # (( )) evalúa aritmética — no necesita $uid, la aritmética de Bash
        # accede a las variables directamente sin el símbolo $
            echo -e "${grayColour}•${endColour} ${yellowColour}${username}${endColour} ${purpleColour}(UID: ${uid})${endColour}"
        fi
    done < "${file_passwd}"
}

# -s: Shells válidas usando expansión ${variable##*/}
function list_valid_shell_users(){
    file_exists
    echo -e "\n${blueColour}Usuarios con shell válida (no nologin/false):${endColour}"

    while IFS=':' read -r username password uid gid info home shell; do
        local shell_bin="${shell##*/}"
        # ${shell##*/} elimina el prefijo más largo que termina en '/'
        # /usr/sbin/nologin → nologin
        # /bin/bash → bash
        # /usr/bin/zsh → zsh
        
        if [[ "${shell_bin}" != "nologin" && "${shell_bin}" != "false" ]]; then
            echo -e "${grayColour}•${endColour} ${yellowColour}${username}${endColour} ${purpleColour}(${shell})${endColour}"
        fi
    done < "${file_passwd}"
}

if [[ "${#}" -eq 0 ]]; then
    # ${#} es equivalente a $# — número de argumentos
    helpPanel
else
    tput civis
    while getopts "u:ish" args; do
        case $args in
            u) parser_user_passwd "${OPTARG}" ;;
            i) list_real_users ;;
            s) list_valid_shell_users ;;
            h) helpPanel; exit 0 ;;
            *) helpPanel; exit 1 ;;
        esac
    done
fi
```

---

## Resultado esperado

```
# ./passwd_parser.sh -u root
Información del usuario: root
UID:     0
GID:     0
Info:    root
Home:    /root
Shell:   /bin/bash

# ./passwd_parser.sh -i
Listando usuarios reales (UID 1000-65534):
• kali (UID: 1000)

# ./passwd_parser.sh -s
Usuarios con shell válida (no nologin/false):
• root (/bin/bash)
• kali (/usr/bin/zsh)
```

---

## Notas técnicas

- `IFS=':' read -r vars... < file` es el idioma correcto para parsear CSV/passwd sin crear procesos
- `${shell##*/}` es equivalente a `basename $shell` pero sin fork
- `(( uid >= 1000 ))` dentro de las variables de `read` — Bash no necesita `$` en aritmética
- `break` dentro de `while` termina solo el loop más interno
- `[[ cond ]] && comando` es un condicional compacto, equivale a `if [[ cond ]]; then comando; fi`
- Las variables declaradas con `local` dentro de funciones no son visibles fuera de ellas
- Sin `read -r`, un backslash al final de línea en `/etc/passwd` causaría un bug de continuación de línea
