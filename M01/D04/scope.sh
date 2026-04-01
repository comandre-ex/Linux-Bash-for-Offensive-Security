#!/usr/bin/env bash

# Colores
greenColour="\e[0;32m\033[1m"
endColour="\033[0m\e[0m"
redColour="\e[0;31m\033[1m"
blueColour="\e[0;34m\033[1m"
yellowColour="\e[0;33m\033[1m"
purpleColour="\e[0;35m\033[1m"
grayColour="\e[0;37m\033[1m"

# Archivo de persistencia
declare -g scope_file="targets.txt"

# Trap para asegurar que el cursor siempre vuelva, pase lo que pase
trap finish EXIT

function finish(){
  tput cnorm
}

function ctrl_c(){
  echo -e "\n${yellowColour}[${endColour}${grayColour}*${endColour}${yellowColour}]${endColour}${redColour} Exiting...${endColour}\n"
  exit 1
}

trap ctrl_c INT QUIT 

function helpPanel(){
  echo -e "\n${blueColour}Uso: $0${endColour}"
  echo -e "\t${purpleColour}-a <ip>${endColour}${grayColour} )${endColour}${yellowColour} Add IP to targets${endColour}"
  echo -e "\t${purpleColour}-l     ${endColour}${grayColour} )${endColour}${yellowColour} List targets${endColour}"
  echo -e "\t${purpleColour}-c     ${endColour}${grayColour} )${endColour}${yellowColour} Count targets${endColour}"
  echo -e "\t${purpleColour}-s <ip>${endColour}${grayColour} )${endColour}${yellowColour} Search target in scope${endColour}"
  echo -e "\t${purpleColour}-h     ${endColour}${grayColour} )${endColour}${yellowColour} Help panel${endColour}\n"
}

function searchTargetToScope(){
  local ip_address="${1}"
  
  if [[ ! -f "$scope_file" ]]; then
    return 1
  fi

  # Buscamos la línea exacta (-x) para evitar falsos positivos como 192.168.1.1 vs 192.168.1.10
  if grep -qx "$ip_address" "$scope_file"; then
    local line_num=$(grep -nx "$ip_address" "$scope_file" | cut -d: -f1)
    echo -e "${yellowColour}IP found at index (line)${endColour}${grayColour}:${endColour}${purpleColour} ${line_num}${endColour}"
    return 0
  else
    return 1
  fi
}

function appendToScope(){
  local ip_address="${1}"
  # Regex corregida: [0-9] en lugar de [0,9]
  local regex_ip="^([0-9]{1,3}\.){3}[0-9]{1,3}$"

  if [[ ! "${ip_address}" =~ $regex_ip ]]; then
    echo -e "${redColour}[!] Invalid IP address format${endColour}"
    return 1
  fi

  if searchTargetToScope "${ip_address}" > /dev/null; then
    echo -e "${yellowColour}[!] IP already in scope${endColour}${grayColour}:${endColour}${purpleColour} ${ip_address}${endColour}"
    return 1
  fi

  echo "$ip_address" >> "$scope_file"
  echo -e "${greenColour}[+] IP added to scope${endColour}${grayColour}:${endColour}${purpleColour} ${ip_address}${endColour}"
}

function listingTargets(){
  if [[ ! -s "$scope_file" ]]; then
    echo -e "${redColour}[!] The scope is empty${endColour}"
    return
  fi

  echo -e "${blueColour}--- Target List ---${endColour}"
  local i=1
  while read -r line; do
    echo -e "${yellowColour}[${endColour}${purpleColour}${i}${endColour}${yellowColour}]${endColour} ${grayColour}${line}${endColour}"
    let i++
  done < "$scope_file"
}

function countToTargetsInScope(){
  if [[ -f "$scope_file" ]]; then
    local count=$(wc -l < "$scope_file")
    echo -e "${yellowColour}Total objectives${endColour}${grayColour}:${endColour}${purpleColour} ${count} ${endColour}"
  else
    echo -e "${yellowColour}Total objectives${endColour}${grayColour}:${endColour}${purpleColour} 0 ${endColour}"
  fi
}

# --- Main ---

# Solo se ejecuta si el script es llamado directamente, no si es importado
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
  
  # Iniciamos ocultando el cursor
  tput civis

  if [[ $# -eq 0 ]]; then
    helpPanel
  else
    while getopts "a:lcs:h" args; do
      case $args in
        a) appendToScope "${OPTARG}";;
        l) listingTargets;;
        c) countToTargetsInScope;;
        s) searchTargetToScope "${OPTARG}" || echo -e "${redColour}[!] IP not found in scope${endColour}";;
        h) helpPanel; exit 0;;
        *) helpPanel; exit 1;;
      esac
    done
  fi
fi
