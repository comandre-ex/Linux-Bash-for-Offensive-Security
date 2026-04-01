#!/usr/bin/env bash 

# --- Colores ---
greenColour="\e[0;32m\033[1m"
endColour="\033[0m\e[0m"
redColour="\e[0;31m\033[1m"
blueColour="\e[0;34m\033[1m"
yellowColour="\e[0;33m\033[1m"
purpleColour="\e[0;35m\033[1m"
grayColour="\e[0;37m\033[1m"

# --- Manejo de Señales ---
trap ctrl_c INT QUIT
function ctrl_c(){
  echo -e "\n${redColour}[!] Exiting...${endColour}"
  tput cnorm; exit 1
}

trap reset_cursor EXIT 
function reset_cursor(){
  tput cnorm 
}

declare -r file_passwd="/etc/passwd"

# --- Funciones de Validación ---
function file_exists(){
  if [[ ! -f "${file_passwd}" ]]; then
    echo -e "${redColour}[!] Error: No existe ${file_passwd}${endColour}"
    exit 1
  fi 
}

function helpPanel(){
  echo -e "\n${blueColour}Uso: $0${endColour}"
  echo -e "\t${purpleColour}-u <user>${endColour} ${grayColour}→${endColour} ${yellowColour}Buscar usuario específico${endColour}"
  echo -e "\t${purpleColour}-i${endColour}        ${grayColour}→${endColour} ${yellowColour}Listar usuarios reales (UID 1000-65534)${endColour}"
  echo -e "\t${purpleColour}-s${endColour}        ${grayColour}→${endColour} ${yellowColour}Listar usuarios con shell válida${endColour}"
  echo -e "\t${purpleColour}-h${endColour}        ${grayColour}→${endColour} ${yellowColour}Mostrar este panel de ayuda${endColour}\n"
}

# --- Lógica de Parseo ---

# -u: Buscar usuario específico
function parser_user_passwd(){
  file_exists
  local target_user="${1}"
  local found=0

  while IFS=':' read -r username password uid gid info home shell; do
    if [[ "${username}" == "${target_user}" ]]; then
      echo -e "\n${blueColour}Información del usuario: ${yellowColour}${username}${endColour}"
      echo -e "${purpleColour}UID:     ${endColour}${grayColour}${uid}${endColour}"
      echo -e "${purpleColour}GID:     ${endColour}${grayColour}${gid}${endColour}"
      echo -e "${purpleColour}Info:    ${endColour}${grayColour}${info}${endColour}"
      echo -e "${purpleColour}Home:    ${endColour}${grayColour}${home}${endColour}"
      echo -e "${purpleColour}Shell:   ${endColour}${grayColour}${shell}${endColour}"
      found=1; break
    fi 
  done < "${file_passwd}"

  [[ $found -eq 0 ]] && echo -e "${redColour}[!] Usuario '${target_user}' no encontrado.${endColour}"
}

# -i: Usuarios reales usando aritmética (( ))
function list_real_users(){
  file_exists
  echo -e "\n${blueColour}Listando usuarios reales (UID 1000-65534):${endColour}"
  
  while IFS=':' read -r username password uid gid info home shell; do 
    # REQUISITO: Usar aritmética (( ))
    if (( uid >= 1000 && uid <= 65534 )); then
      echo -e "${grayColour}• ${endColour}${yellowColour}${username}${endColour} ${purpleColour}(UID: ${uid})${endColour}"
    fi 
  done < "${file_passwd}"
}

# -s: Shells válidas usando expansión ${variable##*/}
function list_valid_shell_users(){
  file_exists
  echo -e "\n${blueColour}Usuarios con shell válida (no nologin/false):${endColour}"

  while IFS=':' read -r username password uid gid info home shell; do 
    # REQUISITO: Usar expansión para extraer el binario (ej: /bin/bash -> bash)
    local shell_bin="${shell##*/}"
    
    if [[ "${shell_bin}" != "nologin" && "${shell_bin}" != "false" ]]; then
      echo -e "${grayColour}• ${endColour}${yellowColour}${username}${endColour} ${purpleColour}(${shell})${endColour}"
    fi 
  done < "${file_passwd}"
}

# --- Main ---
if [[ "${#}" -eq 0 ]]; then
  helpPanel
else
  tput civis # Ocultar cursor
  while getopts "u:ish" args; do 
    case $args in 
      u) parser_user_passwd "${OPTARG}";; 
      i) list_real_users;;
      s) list_valid_shell_users;;
      h) helpPanel; exit 0;; 
      *) helpPanel; exit 1;;
    esac  
  done  
fi
