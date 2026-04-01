#!/usr/bin/env bash

# Colores
 greenColour="\e[0;32m\033[1m"
 endColour="\033[0m\e[0m"
 redColour="\e[0;31m\033[1m"
 blueColour="\e[0;34m\033[1m"
 yellowColour="\e[0;33m\033[1m"
 purpleColour="\e[0;35m\033[1m"
 turquoiseColour="\e[0;36m\033[1m"
 grayColour="\e[0;37m\033[1m"

 function globalVariables(){
   # Global  Variables 
   declare -g username="$(/usr/bin/id -nu)"
   declare -g date="$(/usr/bin/date  | /usr/bin/cut -d ' ' -f 1-4)"
   declare -g time="$(/usr/bin/date  | /usr/bin/cut -d ' ' -f 5)"
 }


 function logSystem(){
  
  printf "\n${yellowColour}[${endColour}${redColour}*${endColour}${yellowColour}]${endColour}${grayColour}Iniciando reconocimiento.${endColour}\n" 

  printf "\n${purpleColour}username${endColour}${grayColour}:${endColour}${grayColour} ${username} ${endColour}"
  printf "\n${purpleColour}date${endColour}${grayColour}:${endColour}${grayColour} ${date} ${endColour}"
  printf "\n${purpleColour}time${endColour}${grayColour}:${endColour}${grayColour} ${time} ${endColour}"

}


if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  globalVariables
  logSystem
fi
