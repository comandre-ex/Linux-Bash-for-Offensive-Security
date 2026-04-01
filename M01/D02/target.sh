#!/usr/bin/env  bash 

# Colores
greenColour="\e[0;32m\033[1m"
endColour="\033[0m\e[0m"
redColour="\e[0;31m\033[1m"
blueColour="\e[0;34m\033[1m"
yellowColour="\e[0;33m\033[1m"
purpleColour="\e[0;35m\033[1m"
turquoiseColour="\e[0;36m\033[1m"
grayColour="\e[0;37m\033[1m"

trap ctrl_c INT
tput civis 

function ctrl_c(){
  printf "%bExiting...%b" "${redColour}" "${endColour}"
  tput cnorm
  exit  1 
}
function  targetIP() {
  declare -r  regex="^([0-9]{1,3}\.){3}[0-9]{1,3}$"
  
  if [[ $target_ip =~ $regex ]]; then
    IFS='.' read -r -a bytes <<< "$target_ip"
    valid=true 
    for byte in "${bytes[@]}"; do 
      if ((byte > 255)); then
        valid=false 
      fi
    done
    
    if [[ "${valid}" = true ]]; then
      printf "%bIP VALIDA%b %b:%b %b${target_ip}%b\n" "${purpleColour}" "${endColour}" "${yellowColour}" "${endColour}" "${grayColour}" "${endColour}"
    else 
    printf "%bOcteto fuera de rango.%b\n" "${redColour}" "${endColour}"
    fi 
  else 
    printf "%bFormato no valido.%b\n" "${redColour}" "${endColour}"
  fi 
}
function helpPanel() { 
  printf "\n%bAuthor%b %b:%b %bIRVING ST (comandre-ex)%b\n" "${grayColour}" "${endColour}" "${yellowColour}" "${endColour}" "${grayColour}" "${endColour}"
  printf "\t%b-t%b %bTargetIP%b\n" "${purpleColour}"  "${endColour}" "${grayColour}" "${endColour}"
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then

  declare -i  parameter_counter=0 
  while getopts ":t:h" args; do  
    case $args  in 
      t) target_ip=$OPTARG; let parameter_counter+=1;; 
      h) helpPanel;; 
    esac 
  done 

  if [[ $parameter_counter -ne  1 ]]; then
    helpPanel
    tput cnorm 
  else 
    targetIP
    tput cnorm
  fi 
fi  
