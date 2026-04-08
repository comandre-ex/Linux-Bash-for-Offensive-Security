Este ejercicio se centra en el uso de `grep` con expresiones regulares para automatizar tareas de reconocimiento.

---

## Objetivo

Desarrollar una herramienta en Bash que permita:

- Analizar archivos de texto o logs
- Buscar patrones específicos
- Generar estadísticas útiles para recon

---

## Script

```bash
grep_recon.sh
Flags
-t <file> → archivo objetivo a analizar
-i → buscar direcciones IP
-u → buscar usuarios (palabras completas con -w)
-s → mostrar estadísticas del archivo
-h → ayuda
Funcionalidad
Validación de archivo

Antes de procesar:

Verifica que el archivo exista (-f)
Verifica que no esté vacío (-s)
Búsqueda de IPs
grep -nE -o "([0-9]{1,3}\.){3}[0-9]{1,3}" file
-n → número de línea
-o → solo el match
-E → regex extendida
Búsqueda de usuarios
grep -niwE "user|for|session" file
-w → palabra completa
-i → ignore case
Estadísticas

Se calcula:

Total de líneas → wc -l
Líneas vacías → grep -c "^$"
Líneas con contenido → grep -c "[^[:space:]]"
IPs detectadas → grep -Ec
Emails detectados → regex

Regex de email:

[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}
Uso
chmod +x grep_recon.sh

./grep_recon.sh -t access.log -i
./grep_recon.sh -t auth.log -u
./grep_recon.sh -t data.txt -s
Output esperado
IPs
[*] IPs únicas encontradas (con número de línea):
12:192.168.1.1
45:10.10.10.5
Estadísticas
--- ESTADÍSTICAS DEL ARCHIVO ---
Líneas totales:      142
Líneas vacías:       12
Líneas con datos:    130
Total de IPs:        34
Total de Emails:     8
Conceptos aplicados
grep avanzado (-E, -w, -o, -n, -c)
expresiones regulares
validación de archivos en Bash
parsing de argumentos con getopts
manejo de señales con trap
scripting modular
Notas
La detección de IPs es básica y no valida rangos reales
La detección de usuarios es heurística
Herramienta orientada a aprendizaje
Mejora futura
Soporte para regex custom (-e)
Uso de grep -P con \K o lookahead
Extracción directa de emails
Output estructurado (JSON)
Integración con otros scripts del proyecto
Proyecto

Linux Bash for Offensive Security

Proyecto enfocado en:

Bash scripting
Linux
Automatización para pentesting
