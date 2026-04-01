# Ejercicio 001 - Primer Script en Bash

## Nivel

Básico

---

## Enunciado

Crear un script `hola_hacker.sh` que:

1. Imprima un mensaje de inicio
2. Obtenga el usuario actual del sistema
3. Muestre la fecha y hora actual

---

## Objetivo

* Comprender cómo Bash ejecuta comandos
* Crear scripts funcionales
* Introducción a automatización
* Uso de comandos del sistema

---

## Concepto

### ¿Qué es Bash realmente?

Bash es un **intérprete de comandos (shell)** que:

* Parsea entrada del usuario
* Expande variables
* Resuelve comandos en `$PATH`
* Ejecuta procesos mediante `fork()` y `execve()`

Flujo real:

1. Input → parsing
2. Expansiones (`$`, `$(...)`, globbing)
3. Resolución de binarios
4. Ejecución en proceso hijo

---

### Shebang

```bash
#!/bin/bash
```

Define el intérprete.

Sin esto:

* Se usa el shell actual
* Puede romper compatibilidad

---

### Permisos de ejecución

```bash
chmod +x hola_hacker.sh
./hola_hacker.sh
```

Internamente:

* Se valida el bit de ejecución del inode
* El kernel decide si puede ejecutarse

---

### BASH_SOURCE y contexto

```bash
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
```

#### ¿Qué hace?

Diferencia entre:

* Script ejecutado directamente
* Script cargado con `source`

#### Internamente

* `BASH_SOURCE` → array con los scripts cargados
* `${0}` → nombre con el que se invocó

Uso real: evitar ejecución accidental en librerías Bash.

---

### Sustitución de comandos

```bash
$(comando)
```

#### Cómo funciona

* Bash crea un subshell
* Ejecuta el comando
* Captura stdout
* Sustituye el resultado

Ejemplo:

```bash
echo "Usuario: $(whoami)"
```

---

## Comandos utilizados

### `echo`

Salida a stdout.

Limitación: comportamiento no estandarizado entre shells.

---

### `whoami`

Obtiene el usuario actual.

Internamente:

* Usa `getuid()`
* Consulta NSS (`/etc/passwd`, LDAP, etc.)

---

### `date`

Obtiene tiempo del sistema.

Fuente:

* reloj del sistema (kernel)
* RTC (hardware clock)

---

## Conceptos clave

* Ejecución de procesos
* stdout
* subshells
* interacción con el sistema

---

## Solución

```bash
#!/bin/bash

# Evitar ejecución si es sourceado
if [[ "${BASH_SOURCE[0]}" != "${0}" ]]; then
    return
fi

echo "[*] Iniciando reconocimiento..."
echo "Usuario: $(whoami)"
echo "Fecha: $(date)"
```

---

## Explicación

1. Se valida el contexto de ejecución
2. Se imprime mensaje inicial
3. Se obtiene usuario con `whoami`
4. Se obtiene fecha con `date`
5. Se usa sustitución de comandos

---

## Notas técnicas

* `$(...)` crea subshells (coste de proceso)
* `whoami` depende de NSS
* `date` depende del kernel
* `echo` puede variar → usar `printf` en scripts críticos

---

## Resultado esperado

```text
[*] Iniciando reconocimiento...
Usuario: kali
Fecha: Tue Mar 30 12:00:00 UTC 2026
```

