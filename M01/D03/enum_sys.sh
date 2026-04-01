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

# VARIABLES  GLOBALES.
source /etc/os-release
# VARIABLES LOCALES
sistema=$(uname -o)
kernel_version=$(uname -r)
arquitectura=$(uname -m)
distribucion=$ID
user=$USER 
grupos_user=$(getent group  | grep   "${user}$" | cut -d':' -f1)
# USUARIOS VALIDOS/PUERTOS VARIABLES
mapfile -t usuarios_validos < <(grep "sh$" /etc/passwd | cut -d':' -f1)
mapfile -t puertos < <(ss -tulnp | awk '{split($5,a,":"); print a[length(a)]}' | sed -n '2,$p' | uniq -u)

#ctrl_c 
trap ctrl_c INT QUIT 
tput civis
function ctrl_c() {
  echo -ne "${yellowColour}[${endColour}${purpleColour}*${endColour}${yellowColour}]${endColour} ${grayColour} Exiting...${endColour}"
  tput cnorm
  exit 1  
}

function helpPanel() {
  echo -ne "\n${purpleColour}-e${endColour}${grayColour})${endColour}${yellowColour}GetSystemInfo${endColour}"
  echo -ne "\n${purpleColour}-h${endColour}${grayColour})${endColour}${yellowColour}HelpPanel${endColour}\n"
}

# KERNEL ENUM  INFO.  
function kernelInfo() {
  echo -ne "\n${yellowColour}SISTEMA${endColour}${grayColour}:${endColour}${purpleColour}${sistema} ${endColour}"
  echo -ne "\n${yellowColour}VERSION DEL KERNEL${endColour}${grayColour}:${endColour}${purpleColour} ${kernel_version} ${endColour}"
  echo -ne "\n${yellowColour}ARQUITECTURA${endColour}${grayColour}:${endColour}${purpleColour}${arquitectura}${endColour}"
}

function distroInfo() {
  echo -ne "\n${yellowColour}DISTRIBUCION${endColour}${grayColour}:${endColour}${purpleColour}${ID} ${endColour}"
}

function userInfo(){
  echo -ne "\n${yellowColour}USER${endColour}${grayColour}:${endColour}${purpleColour}${user} ${endColour}"
  echo -ne "\n${yellowColour}GRUPOS DEL USUARIO ${user} ${endColour}${grayColour}:${endColour}${purpleColour}${grupos_user} ${endColour}"
}

function validUsers() {
  local old_ifs=$IFS 
  IFS=','

  echo -ne "\n${yellowColour}USUARIOS VALIDOS${endColour}${grayColour}:${endColour}${purpleColour}${usuarios_validos[*]}${endColour}\n"
  
  IFS=${old_ifs}
} 

function openPorts() {
  local old_ifs=$IFS 
  IFS=','
  echo -ne "${yellowColour}PUERTOS EN LISTENING${endColour}${grayColour}:${endColour}${purpleColour}${puertos[*]}${endColour}\n"
  
  IFS=${old_ifs}

}

function GetSystemInfo() {
    kernelInfo
    distroInfo
    userInfo
    validUsers
    openPorts 
}


if [[ "${BASH_SOURCE}" == "${0}" ]]; then 
      declare -i parameter_counter=0
      while getopts "eh" args; do 
         case $args in 
           e) GetSystemInfo; ((parameter_counter++));;
           h) helpPanel; exit 0;;
           *) helpPanel; exit 1;;
         esac 
      done

      if [[ $parameter_counter -eq 0 ]]; then 
             helpPanel
      fi
      tput cnorm 
fi  
