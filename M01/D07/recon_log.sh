#!/usr/bin/env bash 

# --- Colores ---
greenColour="\e[0;32m\033[1m"
endColour="\033[0m\e[0m"
redColour="\e[0;31m\033[1m"
blueColour="\e[0;34m\033[1m"
yellowColour="\e[0;33m\033[1m"
purpleColour="\e[0;35m\033[1m"
grayColour="\e[0;37m\033[1m" 

# --- Directory Logs --- 
declare -r directory="/tmp/logs"
declare -r route_file_ping_logs="${directory}/ping_logs.log"
declare -r route_file_port_logs="${directory}/port_logs.log"
declare -r route_file_output_logs="${directory}/output.txt"
declare -r route_file_error_logs="${directory}/errors.txt"

# --- Signal Management --- 
trap ctrl_c INT QUIT 
trap 'tput cnorm' EXIT  

function ctrl_c(){
  echo -e "\n${redColour}[!] Exiting...${endColour}"
  tput cnorm
  exit 1
}

# --- Help Panel ---
function helpPanel(){
  echo -e "\n${blueColour}Uso: $0${endColour}"
  echo -e "\t${purpleColour}-t <target ip>${endColour} ${grayColour}→${endColour} ${yellowColour}Ping Log${endColour}"
  echo -e "\t${purpleColour}-p <target ip>${endColour} ${grayColour}→${endColour} ${yellowColour}Top Ports Scan${endColour}"
  echo -e "\t${purpleColour}-e <cmd>${endColour} ${grayColour}→${endColour} ${yellowColour}Execute Command${endColour}"
  echo -e "\t${purpleColour}-l${endColour}      ${grayColour}→${endColour} ${yellowColour}Show Logs${endColour}"
  echo -e "\t${purpleColour}-c${endColour}      ${grayColour}→${endColour} ${yellowColour}Clear Logs${endColour}"
  echo -e "\t${purpleColour}-h${endColour}      ${grayColour}→${endColour} ${yellowColour}Help Panel${endColour}\n"
}

# --- Ensure logs directory exists ---
function ensureDirectory(){
  [[ ! -d "${directory}" ]] && mkdir -p "${directory}" 2>/dev/null
}

# --- Validación IP ---
function validateIP(){
  local ip="${1}"
  local regex="^([0-9]{1,3}\.){3}[0-9]{1,3}$"

  [[ "${ip}" =~ ${regex} ]] || return 1

  IFS='.' read -r o1 o2 o3 o4 <<< "${ip}"
  for octet in $o1 $o2 $o3 $o4; do
    ((octet >= 0 && octet <= 255)) || return 1
  done

  return 0
}

# --- Log Number ---
function getLogNumber(){
  local file="${1}"

  [[ ! -f "${file}" ]] && echo 1 && return

  local count
  count=$(grep -c "^========== LOG" "${file}")

  echo $((count + 1))
}

# --- Ping Log ---
function pingLog(){
  local target_ip="${1}"

  ensureDirectory

  if ! validateIP "${target_ip}"; then
    echo -e "${redColour}[!] IP inválida:${endColour} ${purpleColour}${target_ip}${endColour}"
    return 1
  fi

  echo -e "\n${blueColour}[*] Haciendo ping a ${target_ip}...${endColour}\n"

  local output
  output=$(ping -c1 "${target_ip}" 2>/dev/null)

  local log_number
  log_number=$(getLogNumber "${route_file_ping_logs}")

  if [[ -z "${output}" ]]; then
    echo -e "${redColour}[!] Host no responde${endColour}"
  else
    local ttl time
    ttl=$(echo "${output}" | grep -oP "ttl=\K\d+")
    time=$(echo "${output}" | grep -oP "time=\K[\d\.]+")

    echo -e "${greenColour}[+] Host activo${endColour}"
    echo -e "${grayColour}•${endColour} ${yellowColour}IP:${endColour}   ${purpleColour}${target_ip}${endColour}"
    echo -e "${grayColour}•${endColour} ${yellowColour}TTL:${endColour}  ${purpleColour}${ttl:-N/A}${endColour}"
    echo -e "${grayColour}•${endColour} ${yellowColour}Time:${endColour} ${purpleColour}${time:-N/A} ms${endColour}"

    {
      echo "========== LOG ${log_number} =========="
      echo "Target : ${target_ip}"
      echo "Fecha  : $(date '+%Y-%m-%d %H:%M:%S')"
      echo "Status : UP"
      echo "TTL    : ${ttl:-N/A}"
      echo "Time   : ${time:-N/A} ms"
      echo "======================================"
      echo ""
    } >> "${route_file_ping_logs}"
  fi

  echo -e "\n${grayColour}•${endColour} ${yellowColour}Ping log #${log_number} guardado en${endColour}${grayColour}:${endColour} ${purpleColour}${route_file_ping_logs}${endColour}"
}

# --- Port Scan ---
function commonPortScan(){
  local target_ip="${1}"

  ensureDirectory

  if ! validateIP "${target_ip}"; then
    echo -e "${redColour}[!] IP inválida:${endColour} ${purpleColour}${target_ip}${endColour}"
    return 1
  fi

  echo -e "\n${blueColour}[*] Escaneando puertos en ${target_ip} (1-1000)...${endColour}\n"

  local scan_output
  scan_output=$(nc -n -z -v -w 1 "${target_ip}" 1-1000 2>&1)

  # Parsing correcto para tu nc
  local open_ports
  open_ports=$(echo "${scan_output}" | grep -oP "\d+(?= port \[)")

  local log_number
  log_number=$(getLogNumber "${route_file_port_logs}")

  if [[ -n "${open_ports}" ]]; then
    echo -e "${greenColour}[+] Puertos abiertos:${endColour}\n"

    while read -r port; do
      [[ -z "${port}" ]] && continue
      printf "${grayColour}•${endColour} ${yellowColour}Puerto${endColour} ${purpleColour}%-5s${endColour}\n" "${port}"
    done <<< "${open_ports}"
  else
    echo -e "${redColour}[!] No se encontraron puertos abiertos${endColour}"
  fi

  {
    echo "========== LOG ${log_number} =========="
    echo "Target : ${target_ip}"
    echo "Fecha  : $(date '+%Y-%m-%d %H:%M:%S')"
    echo "Rango  : 1-1000"

    if [[ -n "${open_ports}" ]]; then
      while read -r port; do
        [[ -z "${port}" ]] && continue
        echo "OPEN PORT -> ${port}/tcp"
      done <<< "${open_ports}"
    else
      echo "No open ports found"
    fi

    echo "======================================"
    echo ""
  } >> "${route_file_port_logs}"

  echo -e "\n${grayColour}•${endColour} ${yellowColour}Port log #${log_number} guardado en${endColour}${grayColour}:${endColour} ${purpleColour}${route_file_port_logs}${endColour}"
}

# --- Execute Command ---
function executeCommand(){
  local cmd="${1}"

  ensureDirectory

  [[ -z "${cmd}" ]] && return

  local log_number
  log_number=$(getLogNumber "${route_file_output_logs}")

  echo -e "\n${blueColour}[*] Ejecutando:${endColour} ${purpleColour}${cmd}${endColour}\n"

  local stdout stderr
  stdout=$(eval "${cmd}" 2> /tmp/.err)
  stderr=$(cat /tmp/.err 2>/dev/null)
  rm -f /tmp/.err

  [[ -n "${stdout}" ]] && echo -e "${greenColour}[+] Output:${endColour}\n${stdout}"
  [[ -n "${stderr}" ]] && echo -e "${redColour}[!] Error:${endColour}\n${stderr}"

  {
    echo "========== LOG ${log_number} =========="
    echo "CMD   : ${cmd}"
    echo "Fecha : $(date '+%Y-%m-%d %H:%M:%S')"
    echo "======================================"
    echo "${stdout}"
    echo ""
  } >> "${route_file_output_logs}"

  {
    echo "========== LOG ${log_number} =========="
    echo "CMD   : ${cmd}"
    echo "Fecha : $(date '+%Y-%m-%d %H:%M:%S')"
    echo "======================================"
    echo "${stderr}"
    echo ""
  } >> "${route_file_error_logs}"
}

# --- Show Logs ---
function showLogs(){
  ensureDirectory

  for file in "${route_file_ping_logs}" "${route_file_port_logs}" "${route_file_output_logs}" "${route_file_error_logs}"; do
    [[ -f "${file}" ]] && {
      echo -e "${yellowColour}===== $(basename "${file}") =====${endColour}"
      cat "${file}"
      echo ""
    }
  done
}

# --- Clear Logs ---
function clearLogs(){
  rm -f "${directory}"/* 2>/dev/null
  echo -e "\n${greenColour}[+] Logs eliminados${endColour}"
}

# --- Main ---
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
  if [[ $# -eq 0 ]]; then
    helpPanel 
  else 
    while getopts "t:p:e:hlc" args; do 
      case "${args}" in 
        t) pingLog "${OPTARG}" ;;
        p) commonPortScan "${OPTARG}" ;; 
        e) executeCommand "${OPTARG}" ;;
        l) showLogs ;;
        c) clearLogs ;;
        h|*) helpPanel ;;
      esac 
    done
  fi
fi
