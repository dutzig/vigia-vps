#!/usr/bin/env bash
# Offline check of vigia.sh: network, Telegram, git and gh are replaced by stubs.
source "$(dirname "$0")/vigia.sh"
D=$(mktemp -d); cd "$D"; PAUSA=0 ESPERA=0 DURACAO=2 TROCA=2 falhas=0
avisa() { echo "AVISO $1" >> log; }
salva() { :; }
outra_maquina() { echo "OUTRA $1" >> log; [ "$GH_OK" = 1 ]; }
responde() { [ "$REDE" = 1 ]; }
caso() {  # name, state before, network, confirma, gh ok, expected log (regex), expected state
  echo "$2" > estado.txt; : > log; REDE=$3 CONFIRMA=$4 GH_OK=$5 TESTE=false
  principal > /dev/null
  local l; l=$(cut -c1-12 log | tr '\n' ';')
  if [[ "$l" =~ ^$6$ ]] && [ "$(cat estado.txt)" = "$7" ]; then echo "ok   $1"
  else echo "FAIL $1: log='$l' state=$(cat estado.txt)"; falhas=1; fi
}
caso "one runner sees it down: no alert, asks another" no_ar 0 false 1 'OUTRA true;' no_ar
caso "second runner sees it up: silence"               no_ar 1 true  1 '' no_ar
caso "second runner agrees: one alert, then swaps"     no_ar 0 true  1 'AVISO 🔴[^;]*;OUTRA false;' fora
caso "still down: no repeated alert, swaps"            fora  0 false 1 'OUTRA false;' fora
caso "back up: one notice"                             fora  1 false 1 'AVISO 🟢[^;]*;' no_ar
caso "cannot start another run: alerts anyway"         no_ar 0 false 0 'OUTRA true;AVISO 🔴[^;]*;(OUTRA false;)+' fora
exit $falhas
