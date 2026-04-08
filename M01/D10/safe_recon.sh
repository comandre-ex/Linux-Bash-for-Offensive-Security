#!/usr/bin/env bash

# --- CONFIGURACIÓN DE SEGURIDAD (REQUISITO EX010) ---
# -u: Error si se usa una variable no definida
# -o pipefail: El error en un pipe (vía |) se propaga
set -uo pipefail

# --- COLORES ---
greenColour="\e[0;32m\033[1m"
endColour="\033[0m\e[0m"
redColour="\e[0;31m\033[1m"
blueColour="\e[0;34m\033[1m"
yellowColour="\e[0;33m\033[1m"
purpleColour="\e[0;35m\033[1m"
grayColour="\e[0;37m\033[1m"

# --- CONTADORES DE ESTADO ---
declare -i ok_tasks=0
declare -i fail_tasks=0

# --- VARIABLES ORIGINALES (RECOLECCIÓN DE DATOS) ---
# Se ejecutan al inicio para llenar los datos que usaremos luego
source /etc/os-release 2>/dev/null || true
sistema=$(uname -o)
kernel_version=$(uname -r)
arquitectura=$(uname -m)
distribucion=${ID:-"unknown"}
user=$USER 
grupos_user=$(getent group | grep "${user}$" | cut -d':' -f1 | xargs | tr ' ' ',')

# Captura de usuarios y puertos en arrays
mapfile -t usuarios_validos < <(grep "sh$" /etc/passwd | cut -d':' -f1)
mapfile -t puertos < <(ss -tulnp | awk '{split($5,a,":"); print a[length(a)]}' | sed -n '2,$p' | uniq -u)

# --- MANEJO DE SEÑALES (TRAPS) ---
trap ctrl_c INT 
trap 'tput cnorm' EXIT 

function ctrl_c() {
  echo -ne "\n${yellowColour}[*] Saliendo del script...${endColour}\n"
  tput cnorm
  exit 1  
}

# --- PANEL DE AYUDA ---
function helpPanel() {
  echo -e "\n${blueColour}SINTAXIS:${endColour}"
  echo -e "\t${purpleColour}-e${endColour} → Enumeración completa"
  echo -e "\t${purpleColour}-v${endColour} → Modo Verbose (set -x)"
  echo -e "\t${purpleColour}-h${endColour} → Ayuda\n"
}

# --- FUNCIONES DE ENUMERACIÓN (CON RETURN EXPLÍCITO) ---

function checkDependencies(){
  local deps=("ss" "awk" "grep" "ps" "uname") 
  for dep in "${deps[@]}"; do
    if ! command -v "${dep}" &>/dev/null; then 
      echo -e "${redColour}[!] Dependencia faltante: $dep${endColour}"
      return 1
    fi 
  done 
  return 0
}

function kernelInfo() {
  echo -ne "${yellowColour}SISTEMA${endColour}${grayColour}:${endColour} ${sistema} "
  echo -ne "| ${yellowColour}KERNEL${endColour}${grayColour}:${endColour} ${kernel_version}\n"
  [[ -n "$sistema" ]] && return 0 || return 1
}

function distroInfo() {
  echo -e "${yellowColour}DISTRIBUCION${endColour}${grayColour}:${endColour} ${distribucion}"
  [[ "$distribucion" != "unknown" ]] && return 0 || return 1
}

function userInfo(){
  echo -e "${yellowColour}USER${endColour}${grayColour}:${endColour} ${user} | ${yellowColour}GRUPOS${endColour}${grayColour}:${endColour} ${grupos_user}"
  [[ -n "$user" ]] && return 0 || return 1
}

function validUsers() {
  echo -e "${yellowColour}USUARIOS VALIDOS${endColour}${grayColour}:${endColour} ${usuarios_validos[*]}"
  [[ ${#usuarios_validos[@]} -gt 0 ]] && return 0 || return 1
} 

function openPorts() {
  echo -e "${yellowColour}PUERTOS${endColour}${grayColour}:${endColour} ${puertos[*]}"
  [[ ${#puertos[@]} -gt 0 ]] && return 0 || return 1
}

# --- EL MANEJADOR (LO QUE AGREGUÉ PARA EL EJERCICIO) ---
# Esta función "envuelve" a las demás para capturar su éxito o fallo
function run_task() {
    local func_name=$1
    
    # Ejecutamos la función y guardamos el código de salida ($?)
    # Redirigimos el output a un temporal para no ensuciar el reporte
    $func_name > /dev/null 2>&1
    local status=$?
    
    if [ $status -eq 0 ]; then
        # Si funcionó, imprimimos la data real y el OK
        $func_name
        echo -e "${greenColour}[+] $func_name\t → OK${endColour}"
        ((ok_tasks++))
    else
        # Si falló, avisamos y sumamos al error
        echo -e "${redColour}[!] $func_name\t → FAILED (exit: $status)${endColour}"
        ((fail_tasks++))
    fi
}

function GetSystemInfo() {
    tput civis # Ocultar cursor
    echo -e "${blueColour}\n[*] INICIANDO SAFE RECON...${endColour}\n"
    
    # Primero validamos dependencias
    if checkDependencies; then
        echo -e "${greenColour}[+] Dependencias → OK${endColour}\n"
        
        # Ejecutamos cada tarea a través del manejador
        run_task "kernelInfo"
        run_task "distroInfo"
        run_task "userInfo"
        run_task "validUsers"
        run_task "openPorts"
    else
        echo -e "${redColour}[!] Error: No se pueden cumplir las dependencias.${endColour}"
        return 1
    fi 
  

    # RESUMEN FINAL (REQUISITO EX010)
    echo -e "\n${grayColour}----------------------------------------${endColour}"
    echo -e "${greenColour}FUNCIONES OK: $ok_tasks${endColour}"
    echo -e "${redColour}FUNCIONES FAILED: $fail_tasks${endColour}"
    echo -e "${grayColour}----------------------------------------${endColour}" 
  }

# --- LÓGICA PRINCIPAL (GETOPTS) ---
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then 
    declare -i parameter_counter=0
    
    while getopts "evh" args; do 
         case $args in 
           e) GetSystemInfo; ((parameter_counter++));;
           v) set -x; ((parameter_counter++));; # Modo Debug
           h) helpPanel; exit 0;;
           *) helpPanel; exit 1;;
         esac 
    done

    if [[ $parameter_counter -eq 0 ]]; then 
         helpPanel
    fi
fi 
