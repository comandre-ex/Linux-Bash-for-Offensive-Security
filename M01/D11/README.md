EJERCICIO #011 — SCRIPT: pipe_scanner.sh
TAREA

Desarrollar una herramienta de descubrimiento de hosts (ping sweep) utilizando pipes y procesamiento en paralelo, capaz de escanear una red completa y procesar resultados en tiempo real.

FLAGS
-r <range>   → Rango de red (Ej: 192.168.1)
-p           → Modo paralelo (multi-proceso con xargs)
-o <file>    → Guardar output en archivo
-h           → Panel de ayuda
CONCEPTOS CLAVE
getopts para parsing de argumentos
Pipes (|) como canal de comunicación
Paralelismo con xargs -P
Lectura en tiempo real con while read
Process substitution < <()
Manejo de señales con trap
Medición de tiempo con $SECONDS
Exportación de funciones (export -f)
Flujo de datos en Bash
FUNCIONAMIENTO
Se recibe un rango de red con -r
Se generan IPs del 1 al 254 con seq
Se envían a xargs para ejecución concurrente
Cada proceso ejecuta run_task:
Realiza ping a la IP
Devuelve OK o FAIL
El proceso principal:
Lee la salida en tiempo real
Clasifica resultados
Incrementa contadores
Se imprime un resumen final con el tiempo total
EJEMPLOS DE USO
./pipe_scanner.sh -r 192.168.1
./pipe_scanner.sh -r 192.168.1 -p
./pipe_scanner.sh -r 192.168.1 -p -o resultados.txt
OUTPUT ESPERADO
[+] 192.168.1.1 → OK
[!] 192.168.1.2 → FAILED
[+] 192.168.1.10 → OK
...
---------------------------------------
Hosts UP: 12 | Hosts DOWN: 242
Tiempo total: 3s
---------------------------------------
ESTRUCTURA INTERNA
run_task()
Ejecuta ping por host
Devuelve estado simple (OK / FAIL)
Pensada para ejecución en paralelo
Pipeline principal
seq 1 254 | xargs -I{} -P "$PARALLEL" bash -c "run_task ${RANGE}.{}"
Genera IPs
Ejecuta procesos concurrentes
Envía resultados por stdout
Lectura en tiempo real
while read -r status ip; do
Consume la salida del pipeline
Procesa resultados en streaming
Actualiza contadores
FIFO (NAMED PIPES)

Un FIFO (First In First Out), también conocido como named pipe, es un mecanismo de comunicación entre procesos en Linux que funciona como un archivo especial.

Características:

Se crea con:

mkfifo canal
Permite comunicación bidireccional entre procesos
Los datos se leen en el mismo orden en que se escriben
Bloquea la ejecución:
Si nadie escribe → el lector espera
Si nadie lee → el escritor espera
Ejemplo básico:

Terminal 1:

cat < canal

Terminal 2:

echo "hola" > canal
Relación con este script:

Aunque pipe_scanner.sh usa pipes anónimos (|), el concepto es el mismo:

Un proceso escribe (run_task)
Otro proceso lee (while read)
El flujo de datos es continuo (streaming)

La diferencia clave:

Tipo de pipe	Característica
Pipe `	`
FIFO (mkfifo)	Persistente, accesible como archivo
Cuándo usar FIFO:
Cuando necesitas desacoplar procesos
Comunicación entre scripts independientes
Debugging o logging avanzado
Arquitecturas tipo producer-consumer
DETALLES IMPORTANTES
export -f run_task es necesario para xargs
< <() permite mantener variables en el proceso padre
tee -a permite logging y visualización simultánea
-W 1 en ping reduce tiempos de espera
El diseño está basado en flujo de datos, no en ejecución secuencial
MANEJO DE ERRORES
Validación obligatoria de -r
Interrupción limpia con CTRL+C
Output estructurado para fácil procesamiento
LO QUE APRENDES
Concurrencia en Bash
Comunicación entre procesos
Uso real de pipes en herramientas de recon
Procesamiento en streaming
Diseño de herramientas CLI eficientes
NIVEL

Intermedio → Avanzado 
