#!/usr/bin/env bash

# Colores
greenColour="\e[0;32m\033[1m"
endColour="\033[0m\e[0m"
redColour="\e[0;31m\033[1m"
blueColour="\e[0;34m\033[1m"
yellowColour="\e[0;33m\033[1m"
purpleColour="\e[0;35m\033[1m"
grayColour="\e[0;37m\033[1m" 

trap ctrl_c INT QUIT 

function ctrl_c(){
  echo -e "\n${yellowColour}[${endColour}${grayColour}*${endColour}${yellowColour}]${endColour} ${purpleColour}Exiting...${endColour}\n"
  tput cnorm; exit 1
}

function helpPanel(){
    echo -e "\n${grayColour}Uso${endColour}${purpleColour}:${endColour} ${purpleColour}$0${endColour}" 
    echo -e "${purpleColour}-i${endColour}${grayColour})${endColour} ${purpleColour}flag${endColour}"
    echo -e "\t\t${yellowColour}Format${endColour}${grayColour}:${endColour} <username>:<password>:<ip_address>"
}

function validFormat(){
  local input="$1"
  local regex="^[^:]+:[^:]+:([0-9]{1,3}\.){3}[0-9]{1,3}$"

  if [[ "$input" =~ $regex ]]; then 
    return 0
  else 
    echo -e "\n${redColour}[!] Error: Formato incorrecto.${endColour}"
    exit 1 
  fi 
}

function parserFlag(){
  validFormat "$1"

  # Definición del diccionario con toda la lógica de recorte
  # ${var%%:*} -> Todo antes del primer ":"
  # ${var%:*}  -> Todo antes del último ":"
  # ${var##*:} -> Todo después del último ":"
  
  declare -A data
  data["Input"]="$1"
  data["Usuario"]="${1%%:*}"
  data["IP"]="${1##*:}"
  
  # Para el password necesitamos quitar el usuario del principio y la IP del final
  local temp="${1#*:}" # Quita el usuario:
  data["Password"]="${temp%:*}" # Quita la :IP
  
  data["Longitud"]="${#1}"
  data["Uppercase"]="${1^^}"
  data["Lowercase"]="${1,,}"

  # Imprimir el contenido del diccionario de forma elegante
  echo -e "\n${blueColour}[+] Información Procesada:${endColour}\n"
  
  for key in "Usuario" "Password" "IP" "Longitud" "Uppercase"; do
    echo -e "${greenColour}[>] ${key}:${endColour} ${grayColour}${data[$key]}${endColour}"
  done
  
  echo -e "\n${yellowColour}[*] Formato Visual:${endColour} ${purpleColour}${data["Usuario"]}${endColour} 🔑 ${purpleColour}${data["Password"]}${endColour} 🌐 ${purpleColour}${data["IP"]}${endColour}"
}

# --- Main ---

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then 
  declare -i parameter_counter=0 
  tput civis

  while getopts "i:h" args; do
    case $args in
      i) flag="${OPTARG}"; let parameter_counter+=1;;
      h) helpPanel; tput cnorm; exit 0;; 
      *) helpPanel; tput cnorm; exit 1;; 
    esac  
  done 

  if [ $parameter_counter -eq 1 ]; then
    parserFlag "$flag"
    tput cnorm
  else 
    helpPanel
    tput cnorm
  fi 
fi
