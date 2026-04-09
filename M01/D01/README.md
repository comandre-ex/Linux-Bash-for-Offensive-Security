# Ejercicio 001 — Primer Script: Variables, Subshells y el Entorno de Bash

**Nivel:** Básico  
**Script:** `hola_hacker.sh`

---

## Enunciado

Crear un script que imprima un mensaje de inicio, obtenga el usuario actual del sistema y muestre la fecha y hora. Simple en superficie, pero es el punto de entrada para entender cómo Bash se relaciona con el kernel.

---

## Teoría

### ¿Qué es Bash realmente?

Bash (Bourne Again SHell) es un **intérprete de comandos** que actúa como intermediario entre el usuario y el kernel de Linux.

Cuando ejecutas un script o un comando, Bash hace lo siguiente internamente:

```
Input del usuario
      ↓
Tokenización (separar en palabras)
      ↓
Expansión de variables ($VAR, $(...), ${...})
      ↓
Expansión de globbing (*, ?, [...])
      ↓
Resolución del comando en $PATH
      ↓
fork() → crea proceso hijo
      ↓
execve() → reemplaza el proceso hijo con el binario
      ↓
El proceso hijo ejecuta y devuelve exit code al padre
```

Bash no ejecuta comandos. Bash **orquesta procesos** usando las llamadas al sistema del kernel.

---

### Variables de entorno — cómo las crea Bash

Cuando Bash arranca (ya sea como shell interactivo o como intérprete de script), hereda las variables de entorno del proceso padre a través de `execve()`. El kernel pasa estas variables en el stack del nuevo proceso.

Bash también crea sus propias variables automáticamente:

| Variable        | Qué contiene                                      |
|-----------------|---------------------------------------------------|
| `$BASH`         | Ruta al binario de Bash                           |
| `$BASH_VERSION` | Versión de Bash en ejecución                      |
| `$BASHPID`      | PID del proceso actual de Bash                    |
| `$PPID`         | PID del proceso padre                             |
| `$UID`          | UID del usuario que ejecuta el script             |
| `$EUID`         | UID efectivo (puede diferir si hay setuid)        |
| `$HOME`         | Directorio home del usuario                       |
| `$USER`         | Nombre de usuario actual                          |
| `$HOSTNAME`     | Nombre del host                                   |
| `$PWD`          | Directorio de trabajo actual                      |
| `$OLDPWD`       | Directorio anterior                               |
| `$PATH`         | Rutas donde Bash busca binarios                   |
| `$SECONDS`      | Segundos transcurridos desde que inició Bash      |
| `$RANDOM`       | Número pseudoaleatorio entre 0 y 32767            |
| `$LINENO`       | Número de línea actual en el script               |
| `$0`            | Nombre del script o shell                         |
| `$#`            | Número de argumentos recibidos                    |
| `$@`            | Todos los argumentos como lista separada          |
| `$*`            | Todos los argumentos como un solo string          |
| `$?`            | Exit code del último comando ejecutado            |
| `$$`            | PID del proceso Bash actual                       |
| `$!`            | PID del último proceso enviado al fondo (&)       |
| `$_`            | Último argumento del comando anterior             |
| `$IFS`          | Internal Field Separator (espacio, tab, newline)  |
| `$BASH_SOURCE`  | Array con los archivos fuente cargados            |
| `$FUNCNAME`     | Array con el nombre de la función actual          |
| `$LINENO`       | Línea actual siendo ejecutada                     |

Estas variables no viven en disco. Viven en la **memoria del proceso Bash**, en el segmento de datos del proceso.

---

### Diferencia entre variable de shell y variable de entorno

Una variable de shell es local al proceso Bash:

```bash
MI_VAR="hola"
# MI_VAR existe en este Bash, no en procesos hijos
```

Una variable de entorno es exportada y los procesos hijos la heredan:

```bash
export MI_VAR="hola"
# MI_VAR pasa al entorno de cualquier proceso que Bash lance
```

Internamente, `export` marca la variable para que sea incluida en el bloque de entorno que `execve()` pasa al proceso hijo.

---

### Shebang — por qué existe

```bash
#!/usr/bin/env bash
```

El shebang no es procesado por Bash. Lo procesa el **kernel de Linux**.

Cuando haces `./script.sh`, el kernel:
1. Lee los primeros 2 bytes del archivo: `#!`
2. Extrae el intérprete indicado: `/usr/bin/env bash`
3. Ejecuta: `/usr/bin/env bash ./script.sh`

`/usr/bin/env` es un binario que busca `bash` en el `$PATH`.
Esto hace al script portable: no asume que Bash está en `/bin/bash`.

Sin shebang, el kernel no sabe cómo ejecutar el archivo y el shell actual lo interpreta, lo cual puede romper el script si el shell actual es `sh`, `zsh` u otro.

---

### Sustitución de comandos — `$(...)` vs backticks

```bash
username="$(id -nu)"
```

Cuando Bash encuentra `$(...)`:
1. Crea un **subshell** (copia del proceso Bash actual usando `fork()`)
2. El subshell ejecuta el comando dentro
3. Captura el **stdout** del subshell
4. Sustituye `$(...)` con ese output (sin el newline final)
5. El subshell termina

El backtick (`` `...` ``) hace lo mismo pero tiene problemas con el anidamiento y el escape de caracteres. `$(...)` es siempre preferible.

**Costo real:** cada `$(...)` crea un proceso hijo. En un script con muchas sustituciones en un loop, esto acumula overhead. Por eso se prefieren las expansiones de parámetros `${var##*/}` cuando es posible — no crean procesos.

---

### `BASH_SOURCE` — diferenciar ejecución de importación

```bash
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    # Código que solo corre si el script es ejecutado directamente
fi
```

`BASH_SOURCE` es un array interno de Bash. Cada vez que un script es cargado (ya sea ejecutado o importado con `source`), Bash empuja su nombre al array.

- `${BASH_SOURCE[0]}` → el script actual siendo procesado
- `${0}` → cómo fue invocado el script

Si alguien hace `source ./script.sh`, `${0}` será el nombre del shell interactivo, no el script. La comparación falla y el bloque no se ejecuta.

Esto es fundamental para scripts modulares: puedes tener funciones en un archivo que se importan con `source` sin que el código principal se ejecute.

---

### `declare -g` — variables globales desde funciones

```bash
function globalVariables(){
    declare -g username="$(id -nu)"
}
```

Por defecto, las variables declaradas dentro de una función son **locales** a esa función. Con `declare -g`, la variable se crea en el scope global del script, visible para todas las funciones y el código principal.

Sin `declare -g`, si haces `username="$(id -nu)"` dentro de una función, esa variable desaparece cuando la función termina... a menos que hayas usado `local` explícitamente, en cuyo caso es intencionalmente local.

---

### `printf` vs `echo`

```bash
printf "\n${yellowColour}[*]${endColour} Iniciando reconocimiento.\n"
```

`echo` tiene comportamiento inconsistente entre shells y sistemas:
- En algunos sistemas `echo -e` interpreta escapes, en otros no
- No existe en POSIX estricto con todas las opciones de Bash

`printf` es consistente, sigue el estándar POSIX, y permite control preciso del formato (igual que C). En scripts de producción o herramientas serias, `printf` es la elección correcta.

---

## El script explicado

```bash
#!/usr/bin/env bash
# El kernel lee el shebang y ejecuta env bash con el script como argumento.
# env busca bash en $PATH, garantizando portabilidad.

function globalVariables(){
    # declare -g crea variables en scope global aunque estemos dentro de una función
    declare -g username="$(/usr/bin/id -nu)"
    # /usr/bin/id es la ruta absoluta al binario id. No dependemos de $PATH.
    # -nu: -n muestra nombre en vez de número, -u muestra el usuario efectivo (EUID)
    # $(...) crea subshell, captura stdout, elimina newline final

    declare -g date="$(/usr/bin/date | /usr/bin/cut -d ' ' -f 1-4)"
    # date devuelve: "Thu Apr 09 12:34:56 UTC 2026"
    # cut -d ' ' usa espacio como delimitador, -f 1-4 toma campos 1 al 4

    declare -g time="$(/usr/bin/date | /usr/bin/cut -d ' ' -f 5)"
    # Campo 5 es la hora: "12:34:56"
}

function logSystem(){
    printf "\n${yellowColour}[${endColour}${redColour}*${endColour}${yellowColour}]${endColour}"
    printf "${grayColour}Iniciando reconocimiento.${endColour}\n"
    # printf con colores ANSI. Los colores son secuencias de escape que la terminal interpreta.
    # \e[0;32m → verde, \033[1m → negrita, \033[0m → reset
    # La terminal (no Bash) procesa estas secuencias. Bash las pasa como texto.

    printf "\n${purpleColour}username${endColour}${grayColour}:${endColour} ${grayColour}${username}${endColour}"
    printf "\n${purpleColour}date${endColour}${grayColour}:${endColour} ${grayColour}${date}${endColour}"
    printf "\n${purpleColour}time${endColour}${grayColour}:${endColour} ${grayColour}${time}${endColour}"
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
    # Solo ejecuta si este archivo es el script principal, no si fue importado con source
    globalVariables
    logSystem
fi
```

---

## Resultado esperado

```
[*] Iniciando reconocimiento.

username: kali
date: Thu Apr 09 12:34
time: 12:34:56
```

---

## Notas técnicas

- Las rutas absolutas (`/usr/bin/id`, `/usr/bin/date`) protegen contra manipulación de `$PATH`
- Cada `$(...)` crea un subshell con `fork()` — costo real de proceso
- Las variables de Bash viven en memoria del proceso, no en disco
- `echo` vs `printf`: usa `printf` en scripts serios, `echo` en snippets rápidos
- `$USER` es una variable de entorno heredada; `$(id -nu)` consulta el sistema directamente y es más confiable
