#!/usr/bin/env bash 

# --- Colors ---
greenColour="\e[0;32m\033[1m"
endColour="\033[0m\e[0m"
redColour="\e[0;31m\033[1m"
blueColour="\e[0;34m\033[1m"
yellowColour="\e[0;33m\033[1m"
purpleColour="\e[0;35m\033[1m"
grayColour="\e[0;37m\033[1m" 

# --- EXIT HANDLING ---
# trap para asegurar que el cursor vuelva a la normalidad al salir o cancelar
trap ctrl_c INT QUIT
trap 'tput cnorm; echo -e "\n${redColour}[!] Saliendo...${endColour}"' EXIT

function ctrl_c(){
  echo -e "\n${redColour}[!] Interrupción detectada...${endColour}"
  exit 1
}

# Ocultar el cursor al iniciar
tput civis

# --- FILE VALIDATION --- 
function FileValidation(){ 
  local file="$1"  
  # ! -f: si no existe | ! -s: si tiene tamaño 0 (está vacío)
  if [[ ! -f "$file" || ! -s "$file" ]]; then 
    echo -e "\n${purpleColour}[${endColour}${redColour}!${endColour}${purpleColour}]${endColour} ${grayColour}Error: El archivo '$file' no existe o está vacío.${endColour}"
    exit 1  
  fi  
}

# --- SEARCH IP (-i) --- 
function searchIP(){
  local file="$1"
  local regex="([0-9]{1,3}\.){3}[0-9]{1,3}"

  echo -e "\n${blueColour}[*] IPs únicas encontradas (con número de línea):${endColour}"
  # -n numera líneas, -E regex extendida, -o solo el match
  grep -nE -o "$regex" "$file" | sort -u
} 

# --- SEARCH USERS (-u) ---
function searchUsers(){
  local file="$1"
  echo -e "\n${blueColour}[*] Usuarios detectados (palabras completas):${endColour}"
  # -w busca palabras completas (requisito del ejercicio)
  grep -niwE "user|for|session" "$file" | sort -u
}

# --- STATISTICS (-s) ---
function fileStats(){
  local file="$1"
  echo -e "\n${blueColour}--- ESTADÍSTICAS DEL ARCHIVO: $file ---${endColour}"
  
  local total=$(wc -l < "$file")
  local empty=$(grep -c "^$" "$file")
  local content=$(grep -c "[^[:space:]]" "$file")
  local ips=$(grep -Ec "([0-9]{1,3}\.){3}[0-9]{1,3}" "$file")
  local emails=$(grep -Ec "[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}" "$file")

  echo -e "${grayColour}Líneas totales:      $total${endColour}"
  echo -e "${grayColour}Líneas vacías:       $empty${endColour}"
  echo -e "${grayColour}Líneas con datos:    $content${endColour}"
  echo -e "${grayColour}Total de IPs:        $ips${endColour}"
  echo -e "${grayColour}Total de Emails:     $emails${endColour}"
}

# --- HELP PANEL ---    
function helpPanel(){
  echo -e "\n${blueColour}Uso: $0 -t <file> [opciones]${endColour}"
  echo -e "\t${purpleColour}-t <file>${endColour}    ${grayColour}→${endColour} ${yellowColour}Target file${endColour}"
  echo -e "\t${purpleColour}-i${endColour}           ${grayColour}→${endColour} ${yellowColour}Search IPs (enumerado)${endColour}"
  echo -e "\t${purpleColour}-u${endColour}           ${grayColour}→${endColour} ${yellowColour}Search Users (-w)${endColour}"
  echo -e "\t${purpleColour}-s${endColour}           ${grayColour}→${endColour} ${yellowColour}Estadísticas completas${endColour}"
  echo -e "\t${purpleColour}-h${endColour}           ${grayColour}→${endColour} ${yellowColour}Help Panel${endColour}\n"
  exit 0
} 

# --- CORE ---
if [ $# -eq 0 ]; then 
  helpPanel 
else 
  target_file=""
  act_ip=0; act_user=0; act_stats=0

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

  # Ejecución lógica
  [[ $act_ip -eq 1 ]] && searchIP "$target_file"
  [[ $act_user -eq 1 ]] && searchUsers "$target_file"
  [[ $act_stats -eq 1 ]] && fileStats "$target_file"
fi
