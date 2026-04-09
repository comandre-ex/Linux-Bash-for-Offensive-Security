# Ejercicio 008 — grep Avanzado y Expresiones Regulares

**Nivel:** Intermedio  
**Script:** `grep_recon.sh`

---

## Enunciado

Crear una herramienta que analice archivos de texto o logs y extraiga información relevante: IPs, patrones de usuarios, y estadísticas del archivo. El motor principal es `grep` con expresiones regulares extendidas.

---

## Teoría

### `grep` — qué es y cómo funciona

`grep` (Global Regular Expression Print) lee entrada línea por línea y imprime aquellas que coinciden con un patrón. Es uno de los binarios más fundamentales en sistemas UNIX.

**Internamente:**
1. Lee el archivo en bloques (buffered I/O)
2. Para cada línea, aplica el motor de regex (ERE, BRE o PCRE según los flags)
3. Si hay match, imprime la línea (o el match, o el contexto, según las opciones)

El motor de regex de `grep` usa la librería del sistema — en Linux con glibc, es ERE/BRE. Con `grep -P`, usa la librería PCRE si está disponible.

---

### Tipos de expresiones regulares en `grep`

| Modo      | Flag     | Descripción                                        |
|-----------|----------|----------------------------------------------------|
| BRE       | (default)| Basic Regular Expressions. Más restrictivo, `+` y `|` requieren `\` |
| ERE       | `-E`     | Extended Regular Expressions. El más común         |
| PCRE      | `-P`     | Perl-Compatible. Más potente, incluye lookaheads   |
| Fixed     | `-F`     | Strings literales, sin regex. Más rápido           |

**Diferencia BRE vs ERE:**

```bash
# BRE (sin -E): los metacaracteres + ? | { } necesitan backslash
grep "192\.\(168\|10\)\." archivo

# ERE (con -E): sintaxis más limpia
grep -E "192\.(168|10)\." archivo
```

Siempre usar `-E` (o equivalentemente `egrep`) para scripts.

---

### Flags esenciales de `grep`

| Flag | Descripción                                                      |
|------|------------------------------------------------------------------|
| `-E` | ERE — habilita metacaracteres extendidos (`+`, `?`, `\|`, etc.) |
| `-P` | PCRE — regex Perl (lookahead, `\d`, `\K`, etc.)                 |
| `-i` | Case-insensitive — no distingue mayúsculas/minúsculas           |
| `-n` | Imprime el número de línea antes de cada match                   |
| `-o` | Solo imprime la parte que coincide, no la línea completa         |
| `-c` | Imprime el número de líneas que coinciden (count)                |
| `-l` | Solo imprime los nombres de archivos con matches                 |
| `-L` | Solo imprime los nombres de archivos SIN matches                 |
| `-v` | Invierte: imprime líneas que NO coinciden                        |
| `-w` | Match de palabra completa (bounded by `\b`)                      |
| `-x` | Match de línea completa (ancla inicio y fin)                     |
| `-r` | Recursivo — busca en directorios                                 |
| `-q` | Silencioso — solo devuelve exit code (0=match, 1=no match)       |
| `-A N`| Imprime N líneas después del match (After)                     |
| `-B N`| Imprime N líneas antes del match (Before)                      |
| `-C N`| Imprime N líneas antes y después (Context)                     |
| `--color`| Colorea los matches en el output                            |

---

### `-o` y `-n` — el combo más usado en parsing

```bash
grep -nE -o "([0-9]{1,3}\.){3}[0-9]{1,3}" archivo
```

- `-n`: cada línea del output tiene el formato `NUMERO_LINEA:match`
- `-o`: imprime solo el match, no la línea completa

Sin `-o`, si una línea contiene múltiples IPs, `grep` imprime la línea entera y no puedes extraer cada IP individualmente.

Con `-o`, cada match es una línea separada:

```
12:192.168.1.1
12:10.0.0.1
45:172.16.0.5
```

---

### `-w` — match de palabra completa

```bash
grep -w "user" archivo
```

`-w` añade word boundaries alrededor del patrón. Equivale a envolver el patrón entre `\b`:

```
\buser\b
```

`\b` es una **zero-width assertion** (aserción de ancho cero): no coincide con un carácter, sino con la posición entre un carácter de palabra (`[a-zA-Z0-9_]`) y uno que no lo es.

Sin `-w`:
- `grep "user" auth.log` también encuentra `username`, `sshuser`, `adduser`

Con `-w`:
- `grep -w "user" auth.log` solo encuentra `user` como palabra completa

---

### `-v` — invertir match

```bash
grep -v "nologin" /etc/passwd
# Imprime todas las líneas que NO contienen "nologin"

grep -vE "nologin|false" /etc/passwd
# Excluye líneas con "nologin" O "false"
```

Muy útil para filtrar ruido — excluir cuentas de sistema, excluir IPs conocidas, etc.

---

### PCRE con `-P` — capacidades avanzadas

```bash
grep -oP "ttl=\K\d+" archivo
```

`\K` es una característica exclusiva de PCRE: **reinicia el inicio del match**. Todo lo que viene antes de `\K` debe coincidir pero no se incluye en el output.

```bash
# Sin \K:
echo "ttl=64" | grep -oP "ttl=\d+"
# Output: ttl=64

# Con \K:
echo "ttl=64" | grep -oP "ttl=\K\d+"
# Output: 64
```

Otras capacidades PCRE no disponibles en ERE:

```bash
\d          # dígito [0-9]
\w          # carácter de palabra [a-zA-Z0-9_]
\s          # whitespace
(?=...)     # lookahead positivo
(?!...)     # lookahead negativo
(?<=...)    # lookbehind positivo
(?<!...)    # lookbehind negativo
```

---

### Regex para IPs, emails y patrones comunes

**IPv4 (formato básico):**

```bash
([0-9]{1,3}\.){3}[0-9]{1,3}
```

**IPv4 (con word boundary para evitar matches en IPs más largas):**

```bash
\b([0-9]{1,3}\.){3}[0-9]{1,3}\b
```

**Email:**

```bash
[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}
```

Desglose del regex de email:
- `[a-zA-Z0-9._%+-]+` → usuario (antes del @): alfanumérico + caracteres especiales permitidos
- `@` — literal
- `[a-zA-Z0-9.-]+` → dominio: alfanumérico + puntos + guiones
- `\.` — punto literal (escapado)
- `[a-zA-Z]{2,}` → TLD: 2 o más letras (`.com`, `.io`, `.co.uk`)

**URLs HTTP/HTTPS:**

```bash
https?://[a-zA-Z0-9./_-]+
```

**Hashes MD5 (32 hex chars):**

```bash
\b[a-fA-F0-9]{32}\b
```

**Hashes SHA256 (64 hex chars):**

```bash
\b[a-fA-F0-9]{64}\b
```

---

### `sort`, `uniq` — post-procesamiento de matches

```bash
grep -oE "([0-9]{1,3}\.){3}[0-9]{1,3}" archivo | sort -u
# sort: ordena las IPs alfabéticamente
# -u: unique — elimina duplicados (equivale a sort | uniq)

grep -oE "([0-9]{1,3}\.){3}[0-9]{1,3}" archivo | sort | uniq -c | sort -rn
# uniq -c: cuenta ocurrencias consecutivas de cada línea
# sort -rn: ordena por número (-n) en reversa (-r) — las más frecuentes primero
```

Este pipeline (IP → count → sort) es fundamental para análisis de logs: identifica las IPs más activas, potenciales atacantes, etc.

---

### Validación de archivos antes de procesar

```bash
function FileValidation(){
    local file="$1"
    if [[ ! -f "$file" || ! -s "$file" ]]; then
        echo "Error: Archivo no existe o está vacío"
        exit 1
    fi
}
```

Siempre validar:
- `-f`: es un archivo regular (no directorio, no device)
- `-s`: tiene tamaño mayor a cero (no está vacío)

Sin esta validación, `grep` sobre un archivo vacío devuelve 0 resultados sin error, lo cual puede parecer que "no hay IPs" cuando en realidad el archivo no tiene contenido.

---

## El script explicado

```bash
#!/usr/bin/env bash

trap ctrl_c INT QUIT
trap 'tput cnorm; echo -e "\n${redColour}[!] Saliendo...${endColour}"' EXIT
# El trap EXIT se ejecuta SIEMPRE que el script termine
# Incluye el mensaje de salida y restaura el cursor

tput civis   # Ocultar cursor al inicio

function FileValidation(){
    local file="$1"
    if [[ ! -f "$file" || ! -s "$file" ]]; then
        echo -e "\n${purpleColour}[${endColour}${redColour}!${endColour}${purpleColour}]${endColour} ${grayColour}Error: El archivo '$file' no existe o está vacío.${endColour}"
        exit 1
    fi
}

function searchIP(){
    local file="$1"
    local regex="([0-9]{1,3}\.){3}[0-9]{1,3}"
    
    echo -e "\n${blueColour}[*] IPs únicas encontradas (con número de línea):${endColour}"
    grep -nE -o "$regex" "$file" | sort -u
    # -n: número de línea, -E: ERE, -o: solo el match
    # sort -u: ordenar y eliminar duplicados
    # Output: "42:192.168.1.1", "15:10.0.0.5", etc.
}

function searchUsers(){
    local file="$1"
    echo -e "\n${blueColour}[*] Usuarios detectados (palabras completas):${endColour}"
    grep -niwE "user|for|session" "$file" | sort -u
    # -n: número de línea
    # -i: case-insensitive (User, USER, user → todos coinciden)
    # -w: palabra completa (no "username", sino "user" aislado)
    # -E: ERE para usar | como OR
}

function fileStats(){
    local file="$1"
    echo -e "\n${blueColour}--- ESTADÍSTICAS DEL ARCHIVO: $file ---${endColour}"
    
    local total=$(wc -l < "$file")
    # wc -l: cuenta líneas. Sin el <, imprime también el nombre del archivo.
    
    local empty=$(grep -c "^$" "$file")
    # ^$: regex que coincide con líneas completamente vacías
    # ^ = inicio de línea, $ = fin de línea, sin nada entre ellos
    
    local content=$(grep -c "[^[:space:]]" "$file")
    # [^[:space:]]: al menos un carácter que no sea whitespace
    # Líneas con al menos un carácter visible
    
    local ips=$(grep -Ec "([0-9]{1,3}\.){3}[0-9]{1,3}" "$file")
    # -E: ERE, -c: count de líneas con matches
    # Cuenta LÍNEAS que contienen IPs, no el número total de IPs
    
    local emails=$(grep -Ec "[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}" "$file")
    # -c: cuenta líneas con emails

    echo -e "${grayColour}Líneas totales:      $total${endColour}"
    echo -e "${grayColour}Líneas vacías:       $empty${endColour}"
    echo -e "${grayColour}Líneas con datos:    $content${endColour}"
    echo -e "${grayColour}Total de IPs:        $ips${endColour}"
    echo -e "${grayColour}Total de Emails:     $emails${endColour}"
}

# --- CORE ---
if [ $# -eq 0 ]; then
    helpPanel
else
    target_file=""
    act_ip=0; act_user=0; act_stats=0
    # Variables flag: 0=inactivo, 1=activo

    while getopts "t:iush" args; do
        case $args in
            t) target_file="${OPTARG}" ;;
            i) act_ip=1 ;;
            u) act_user=1 ;;
            s) act_stats=1 ;;
            h) helpPanel ;;
        esac
    done

    FileValidation "$target_file"
    # Validar DESPUÉS del getopts, no antes
    # Si se llama con -h, no llegamos aquí (helpPanel hace exit)

    # Ejecutar solo las funciones activadas
    [[ $act_ip -eq 1 ]] && searchIP "$target_file"
    [[ $act_user -eq 1 ]] && searchUsers "$target_file"
    [[ $act_stats -eq 1 ]] && fileStats "$target_file"
fi
```

---

## Resultado esperado

```
# ./grep_recon.sh -t access.log -i
[*] IPs únicas encontradas (con número de línea):
12:192.168.1.1
45:10.10.10.5
67:172.16.0.1

# ./grep_recon.sh -t auth.log -s
--- ESTADÍSTICAS DEL ARCHIVO: auth.log ---
Líneas totales:      1420
Líneas vacías:       12
Líneas con datos:    1408
Total de IPs:        342
Total de Emails:     8
```

---

## Notas técnicas

- `grep -E` es ERE; `grep -P` es PCRE — PCRE no siempre está disponible
- `-o` con `-n` produce `LINEA:match` — útil para localización exacta
- `-w` usa `\b` (word boundary) — no confundir con `[^a-zA-Z0-9_]` explícito
- `grep -c` cuenta líneas con match, no número total de matches en una línea
- Para contar matches totales (incluyendo múltiples por línea): `grep -oE "patrón" | wc -l`
- `sort -u` es equivalente a `sort | uniq` pero más eficiente (una sola pasada)
- `[[:space:]]` es POSIX character class — más portable que `[\t ]`
