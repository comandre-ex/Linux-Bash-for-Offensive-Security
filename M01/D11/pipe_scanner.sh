#!/usr/bin/env bash 

# --- COLORES ---
greenColour="\e[0;32m\033[1m"
endColour="\033[0m\e[0m"
redColour="\e[0;31m\033[1m"
blueColour="\e[0;34m\033[1m"
yellowColour="\e[0;33m\033[1m"
purpleColour="\e[0;35m\033[1m"
grayColour="\e[0;37m\033[1m" 

# --- VARIABLES GLOBALES ---
declare -i ok_task=0 
declare -i fail_task=0 

# --- SIGNALS & CLEANUP --- 
# El trap EXIT asegura que el cursor vuelva incluso si el script falla o termina
trap ctrl_c INT
trap 'tput cnorm; echo -e "${endColour}"' EXIT

function ctrl_c() {
  echo -ne "\n${yellowColour}[*] Saliendo...${endColour}\n"
  exit 1  
}

function helpPanel(){
    echo -e "\n${yellowColour}[!] Uso: $0 -r <range> [-p] [-o <output_file>]${endColour}"
    echo -e "\n\t${purpleColour}-r${endColour}${grayColour} Rango de red (Ej: 192.168.1)${endColour}"
    echo -e "\t${purpleColour}-p${endColour}${grayColour} Modo paralelo (20 hilos)${endColour}"
    echo -e "\t${purpleColour}-o${endColour}${grayColour} Archivo de salida${endColour}\n"
    exit 1
}

# --- SEND PING --- 
function run_task(){
  local ip=$1
  # Extraemos el TTL con grep y sed para cumplir el requisito
  local ping_output
  ping_output=$(ping -c 1 -W 1 "$ip" 2>/dev/null)
  
  if [ $? -eq 0 ]; then 
    local ttl=$(echo "$ping_output" | grep -oP 'ttl=\d+' | cut -d= -f2)
    echo "OK $ip $ttl" 
  else 
    echo "FAIL $ip"
  fi
}
export -f run_task

if [ "${BASH_SOURCE[0]}" == "$0" ]; then 
  # --- INIT ---
  tput civis # Ocultar cursor
  START_TIME=$SECONDS
  PARALLEL=1
  OUTPUT_FILE=""
  RANGE=""

  while getopts "r:po:h" args; do  
    case "${args}" in 
      r) RANGE=$OPTARG ;; 
      p) PARALLEL=20 ;; 
      o) OUTPUT_FILE=$OPTARG ;; 
      h|*) helpPanel ;;
    esac 
  done 

  [[ -z "$RANGE" ]] && helpPanel

  echo -e "${blueColour}[*] Iniciando escaneo...${endColour}"

  # --- PROCESAMIENTO ---
  # Usamos Process Substitution para no perder el Scope de las variables ok/fail
  # Pasamos la IP como argumento posicional "$1" en bash -c para evitar inyecciones
  while read -r status ip ttl; do
    if [[ "$status" == "OK" ]]; then
      msg="${greenColour}[+] $ip → OK (ttl=$ttl)${endColour}"
      ((ok_task++))
    else
      msg="${redColour}[!] $ip → FAILED${endColour}"
      ((fail_task++))
    fi

    # Lógica de salida limpia sin abusar de /dev/null
    if [[ -n "$OUTPUT_FILE" ]]; then
      echo -e "$msg" | tee -a "$OUTPUT_FILE"
    else
      echo -e "$msg"
    fi
  done < <(seq 1 254 | xargs -I{} -P "$PARALLEL" bash -c 'run_task "$1"' _ "${RANGE}.{}")

  # --- RESUMEN FINAL ---
  DURATION=$((SECONDS - START_TIME)) 
  echo -e "\n${grayColour}---------------------------------------${endColour}"
  echo -e "${blueColour}Hosts UP: ${greenColour}$ok_task${endColour}${blueColour} | Hosts DOWN: ${redColour}$fail_task${endColour}"
  echo -e "${blueColour}Tiempo total: ${yellowColour}${DURATION}s${endColour}"
  echo -e "${grayColour}---------------------------------------${endColour}"
fi 
