#!/usr/bin/env bash 

# --- Colors --- 
greenColour="\e[0;32m\033[1m"
endColour="\033[0m\e[0m"
redColour="\e[0;31m\033[1m"
blueColour="\e[0;34m\033[1m"
yellowColour="\e[0;33m\033[1m"
purpleColour="\e[0;35m\033[1m"
turquoiseColour="\e[0;36m\033[1m"
grayColour="\e[0;37m\033[1m"

# --- Capturing signals ---
trap ctrl_c INT 
trap 'tput cnorm' EXIT QUIT

function ctrl_c(){
  echo -e "\n${redColour}[!] Saliendo...${endColour}\n"
  tput cnorm; exit 1
}

# --- Help panel ---
function helpPanel(){
  echo -e "\n${blueColour}Uso: $0 [opciones]${endColour}"
  echo -e "\t${purpleColour}-p${endColour}\t${grayColour}→${endColour} ${yellowColour}Top 10 procesos por CPU${endColour}"
  echo -e "\t${purpleColour}-n${endColour}\t${grayColour}→${endColour} ${yellowColour}Auditoría de red (IPs y Puertos)${endColour}"
  echo -e "\t${purpleColour}-u${endColour}\t${grayColour}→${endColour} ${yellowColour}Listar usuarios reales (/etc/passwd)${endColour}"
  echo -e "\t${purpleColour}-l <file>${endColour}\t${grayColour}→${endColour} ${yellowColour}Analizar logs (Conteo de IPs)${endColour}"
  echo -e "\t${purpleColour}-s${endColour}\t${grayColour}→${endColour} ${yellowColour}Resumen del sistema${endColour}"
  echo -e "\t${purpleColour}-h${endColour}\t${grayColour}→${endColour} ${yellowColour}Mostrar este panel de ayuda${endColour}\n"
  exit 0
} 

# --- List Top Processes --- 
function get_top_process(){
  echo -e "\n${blueColour}--- Top 10 Procesos por CPU ---${endColour}"
  printf "${turquoiseColour}%-10s %-10s %s${endColour}\n" "USER" "%CPU" "COMMAND"
  
  # Usamos awk para filtrar columnas y sort para el ranking
  ps aux --sort=-%cpu | awk 'NR>1 && NR<=11 {printf "%-10s %-10s %s\n", $1, $3, $11}'
}

#--- Network Mapping ---
function get_network_audit(){
  echo -e "\n${blueColour}--- Auditoría de Red Activa ---${endColour}"
  printf "${turquoiseColour}%-7s %-15s %-7s %s${endColour}\n" "PROTO" "LOCAL ADDR" "PORT" "PROCESS"
  echo "------------------------------------------------------------"
  
  while read -r proto _ _ _ local_addr _ process_info; do 
    local port="${local_addr##*:}"
    local ip="${local_addr%%:*}" 
    [[ "$ip" == "*" ]] && ip="0.0.0.0"

    local display_proc="-"
    if [[ $process_info =~ users:\(\(\"([^\"]+)\",pid=([0-9]+) ]]; then
      display_proc="${BASH_REMATCH[1]} (${BASH_REMATCH[2]})"
    fi 

    printf "%-7s %-15s %-7s %s\n" "$proto" "$ip" "$port" "$display_proc" 
  done < <(ss -tulnp | tail -n +2)
}

# --- Get users ---
function get_users(){
  echo -e "\n${blueColour}--- Usuarios con Shell Activa ---${endColour}"
  printf "${turquoiseColour}%-15s %-6s %s${endColour}\n" "USER" "UID" "SHELL"
  echo "------------------------------------------------"

  while IFS=':' read -r user _ uid _ _ _ shell ;do 
    [[ "${shell}" =~ nologin|false ]] && continue 
    printf "%-15s %-6s %s\n" "$user" "$uid" "$shell"
  done < "/etc/passwd"
}

# --- Analyze log ---
function analyze_log() {
    local log_file="$1"
    [[ ! -f "$log_file" ]] && { echo -e "${redColour}[!] Error: Archivo no encontrado${endColour}"; return 1; }

    echo -e "\n${blueColour}--- Análisis de IPs en Log: $log_file ---${endColour}"
    printf "${turquoiseColour}%-10s %-15s${endColour}\n" "CONTEO" "IP"
    
    grep -oE "\b([0-9]{1,3}\.){3}[0-9]{1,3}\b" "$log_file" | sort | uniq -c | sort -rn | \
    awk '{printf "%-10s %-15s\n", $1, $2}'
}

# --- Summary ---
function summary(){
  echo -e "\n${blueColour}--- Resumen del Sistema ---${endColour}"
  local total_users=$(awk -F: '!/nologin|false/ {count++} END{print count}' /etc/passwd)
  local total_ports=$(ss -tuln | tail -n +2 | wc -l)
  local total_process=$(ps aux | tail -n +2 | wc -l)

  echo -e "${yellowColour}Usuarios Reales:${endColour} $total_users"
  echo -e "${yellowColour}Puertos Abiertos:${endColour} $total_ports"
  echo -e "${yellowColour}Procesos Totales:${endColour} $total_process"
}

# --- Main Logic ---
if [[ $# -eq 0 ]]; then
  helpPanel
else
  while getopts "pnul:sh" arg; do
    case "${arg}" in
      p) get_top_process ;;
      n) get_network_audit ;;
      u) get_users ;;
      l) analyze_log "${OPTARG}" ;;
      s) summary ;;
      h|*) helpPanel ;;
    esac
  done
fi
