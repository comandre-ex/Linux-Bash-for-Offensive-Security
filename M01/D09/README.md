## Objetivo

Desarrollar una herramienta en Bash que permita:

- Analizar procesos del sistema
- Inspeccionar red activa
- Listar usuarios del sistema
- Procesar logs
- Generar un resumen general

Todo apoyado en `awk`.

---

## Script

```bash
awk_recon.sh
Flags
-p → top 10 procesos por uso de CPU
-n → auditoría de red (IPs y puertos activos)
-u → listar usuarios desde /etc/passwd
-l <file> → analizar log y contar IPs
-s → resumen del sistema
-h → ayuda
Funcionalidad
Procesos (Top CPU)
ps aux --sort=-%cpu | awk 'NR>1 && NR<=11 {printf "%-10s %-10s %s\n", $1, $3, $11}'
Ordena por CPU
Usa awk para formatear columnas
Muestra top 10 procesos
Red (IPs y Puertos)
ss -tulnp | awk 'NR>1 {split($5,a,":"); print $1, a[length(a)]}'
Extrae protocolo
Extrae puerto desde dirección local
Parsing de output de ss
Usuarios (/etc/passwd)
awk -F: '{printf "%-15s %-6s %s\n", $1, $3, $7}'
-F: define separador
Formato tipo tabla con printf
Muestra usuario, UID y shell
Análisis de logs
awk '{ip[$1]++} END{for(i in ip) print ip[i], i}' file | sort -rn
Cuenta ocurrencias de IPs
Usa arrays en awk
Ordena por frecuencia
Resumen del sistema

Calcula:

Usuarios reales → /etc/passwd
Procesos activos → ps
Puertos en escucha → ss
Uso
chmod +x awk_recon.sh

./awk_recon.sh -p
./awk_recon.sh -n
./awk_recon.sh -u
./awk_recon.sh -l access.log
./awk_recon.sh -s
Output esperado
Usuarios
Usuario         UID    Shell
---------------------------------
root            0      /bin/bash
nobody          65534  /usr/bin/nologin
irving          1000   /bin/bash
Resumen
Usuarios totales  : 32
Procesos activos  : 124
Puertos escucha   : 8
Conceptos aplicados
awk (NR, arrays, printf, split)
procesamiento de texto estructurado
parsing de comandos del sistema (ps, ss)
lectura de /etc/passwd
uso de getopts
manejo de señales con trap
scripting modular
Notas
Algunas partes combinan awk con otras herramientas (sort, grep)
El parsing depende del formato del sistema
Pensado como herramienta de aprendizaje
Mejora futura
Uso de rutas absolutas (/usr/bin/awk, /usr/bin/ss)
Exportar resultados a archivo
Output en formato JSON
Integración con otros módulos del proyecto
Mayor uso de awk puro (reducir dependencias externas)
Proyecto

Linux Bash for Offensive Security

Proyecto enfocado en:

Bash scripting
Linux
Automatización para pentesting
