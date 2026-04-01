# Ejercicio 002 - Argumentos y Validación de Entrada

## Nivel

Básico - Intermedio

---

## Enunciado

Crear un script `target.sh` que reciba una dirección IP como argumento y:

1. Valide si se proporcionó un argumento
2. Verifique que el formato de la IP sea correcto
3. Muestre mensajes según el resultado de la validación

---

## Objetivo

* Manejo de argumentos en Bash
* Validación de entrada
* Uso de expresiones regulares
* Control de flujo con condicionales

---

## Concepto

### Argumentos en Bash

Cuando se ejecuta un script:

```bash
./script.sh arg1 arg2
```

Bash asigna automáticamente:

* `$0` → nombre del script
* `$1` → primer argumento
* `$2` → segundo argumento
* `$#` → número de argumentos
* `$@` → todos los argumentos

Internamente, Bash construye un array posicional con estos valores que vive en el contexto del proceso.

---

### Validación de argumentos

```bash
if [[ $# -eq 0 ]]; then
    echo "Sin argumentos"
fi
```

#### Explicación

* `[[ ... ]]` → test extendido de Bash (no es un binario, es parte del lenguaje)
* `-eq` → comparación numérica

Operadores:

* `-eq` → igual
* `-ne` → distinto
* `-gt` → mayor
* `-lt` → menor

---

### BASH_SOURCE y control de ejecución

```bash
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    echo "Ejecutado directamente"
fi
```

#### ¿Qué es BASH_SOURCE?

Es un array interno de Bash que contiene la ruta de los archivos que están siendo ejecutados o cargados.

* `${BASH_SOURCE[0]}` → script actual
* `${0}` → cómo fue invocado el script

#### ¿Para qué sirve?

Permite diferenciar entre:

* Script ejecutado → `./script.sh`
* Script importado → `source script.sh`

Esto es crítico cuando construyes herramientas modulares.

---

### Expresiones regulares en Bash

Bash usa **ERE (Extended Regular Expressions)** en:

```bash
[[ string =~ regex ]]
```

No es PCRE (como en Python o grep -P), tiene limitaciones.

---

### Cómo funciona internamente `=~`

* Bash compila la regex usando la librería del sistema (glibc regex)
* Evalúa contra la cadena izquierda
* Si hay match → exit code 0
* Si no → exit code 1

Esto permite usarlo directamente en condicionales.

---

### Análisis profundo de regex IPv4

```text
^([0-9]{1,3}\.){3}[0-9]{1,3}$
```

Componentes:

* `^` → inicio (evita basura antes)
* `[0-9]{1,3}` → 1 a 3 dígitos
* `\.` → punto literal (escapado)
* `{3}` → repite patrón 3 veces
* `$` → fin (evita basura después)

Problema: valida estructura, no lógica.

---

### Validación real (0–255)

```bash
^((25[0-5]|2[0-4][0-9]|1?[0-9]{1,2})\.){3}(25[0-5]|2[0-4][0-9]|1?[0-9]{1,2})$
```

#### Desglose real

Cada octeto:

* `25[0-5]` → 250–255
* `2[0-4][0-9]` → 200–249
* `1?[0-9]{1,2}` → 0–199

Uso de `|` → OR lógico dentro de regex

Esto fuerza validación numérica real, no solo formato.

---

### Errores comunes con regex en Bash

* Poner comillas en la regex:

```bash
[[ $ip =~ "$regex" ]]  # ❌ rompe el patrón
```

* No escapar puntos
* Usar sintaxis PCRE (no soportada)

---

### Colores en Bash

```bash
green="\033[0;32m"
red="\033[0;31m"
reset="\033[0m"
```

Esto son secuencias ANSI que la terminal interpreta.

---

## Conceptos clave

* Entrada del usuario
* Validación antes de ejecución
* Regex a nivel sistema
* Diferencia entre ejecutar y sourcear scripts

---

## Solución

```bash
#!/bin/bash

# Colores
green="\033[0;32m"
red="\033[0;31m"
yellow="\033[1;33m"
reset="\033[0m"

# Verificar ejecución directa
if [[ "${BASH_SOURCE[0]}" != "${0}" ]]; then
    return
fi

# Validar argumentos
if [[ $# -eq 0 ]]; then
    echo -e "${yellow}[*] Uso: $0 <IP>${reset}"
    exit 1
fi

ip="$1"

# Regex IPv4 completa
regex='^((25[0-5]|2[0-4][0-9]|1?[0-9]{1,2})\.){3}(25[0-5]|2[0-4][0-9]|1?[0-9]{1,2})$'

# Validación
if [[ $ip =~ $regex ]]; then
    echo -e "${green}[+] Target establecido: $ip${reset}"
else
    echo -e "${red}[-] IP inválida: $ip${reset}"
fi
```

---

### Manejo avanzado de argumentos: getopts

Para scripts más profesionales no se usan solo `$1`, `$2`, sino flags tipo:

```bash
./script.sh -t 192.168.1.1 -p 80
```

Para esto se usa `getopts`.

---

### Sintaxis básica

```bash
while getopts "t:p:" opt; do
    case $opt in
        t) target="$OPTARG" ;;
        p) port="$OPTARG" ;;
        *) echo "Uso: $0 -t <IP> -p <PORT>" ; exit 1 ;;
    esac
done
```

---

### Explicación

#### `while getopts`

* `getopts` recorre los argumentos uno por uno
* `while` permite procesarlos en loop

---

#### Cadena `"t:p:"`

Define qué flags acepta el script:

* `t:` → flag `-t` requiere argumento
* `p:` → flag `-p` requiere argumento

Si no lleva `:` → es un flag booleano

---

#### Variable `$opt`

Contiene la opción actual:

* `t` → cuando se usa `-t`
* `p` → cuando se usa `-p`

---

#### `$OPTARG`

Contiene el valor asociado al flag.

Ejemplo:

```bash
./script.sh -t 192.168.1.1
```

* `$opt` → `t`
* `$OPTARG` → `192.168.1.1`

---

#### Internamente

* `getopts` usa el array posicional (`$@`)
* Mantiene un índice interno (`OPTIND`)
* Va consumiendo argumentos conforme avanza

---

### Errores comunes

* No usar `:` cuando el argumento es obligatorio
* No manejar casos inválidos (`*` en case)
* Mezclar `$1` con `getopts` sin resetear `OPTIND`

---

## Notas técnicas

* `[[ ]]` es parte del lenguaje, no un comando externo
* `=~` usa regex del sistema (no PCRE)
* `BASH_SOURCE` permite diseñar scripts reutilizables
* Validar input evita bugs y vulnerabilidades

---

## Resultado esperado

```text
[*] Uso: ./target.sh <IP>

[+] Target establecido: 192.168.1.1

[-] IP inválida: 999.999.999.999
```

