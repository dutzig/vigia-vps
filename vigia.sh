#!/usr/bin/env bash
# Checks the VPS from outside and alerts on Telegram only when the state changes.
# A single GitHub runner can lose its route to the VPS (false alarms on 2026-12-17), so a
# "down" seen by one runner is confirmed by a second run, on another machine, before alerting.
# While the VPS is down, the runner is also swapped every few minutes, so a bad one cannot stay blind.
set -e
PAUSA=${PAUSA:-120} ESPERA=${ESPERA:-25} DURACAO=${DURACAO:-21000} TROCA=${TROCA:-4}

avisa() { curl -sf -m 20 "https://api.telegram.org/bot${TG_TOKEN}/sendMessage" \
            --data-urlencode "chat_id=${TG_CHAT}" --data-urlencode "text=$1" > /dev/null; }
responde() {   # SSH OR panel (nginx): only "down" if NOTHING answers
  timeout 8 bash -c "</dev/tcp/${ALVO}/22" 2>/dev/null && return 0
  timeout 8 bash -c "</dev/tcp/${ALVO}/8445" 2>/dev/null && return 0
  return 1
}
checa() {      # 4 tries over ~1.5 min
  for i in 1 2 3 4; do responde && { echo no_ar; return; }; sleep "$ESPERA"; done
  echo fora
}
outra_maquina() { gh workflow run vigia.yml --ref "$GITHUB_REF_NAME" -f confirma="$1"; }
salva() {
  git add estado.txt ultimo_mes.txt
  git diff --cached --quiet && return 0
  git commit -qm "estado: $1"; git pull -q --rebase && git push -q
}

principal() {
  if [ "$TESTE" = "true" ]; then
    avisa "✅ Teste do vigia da VPS (GitHub). VPS agora: $(checa)."
    return 0
  fi
  local fim estado antes mes voltas_fora=0
  fim=$(( $(date +%s) + DURACAO ))
  while [ "$(date +%s)" -lt "$fim" ]; do
    estado=$(checa)
    antes=$(cat estado.txt 2>/dev/null || echo no_ar)
    echo "$(date -u +%FT%TZ) $estado (antes: $antes, confirma: ${CONFIRMA:-false})"
    if [ "$estado" = fora ] && [ "$antes" != fora ] && [ "$CONFIRMA" != "true" ]; then
      outra_maquina true && return 0
      echo "could not start the confirmation run; alerting from this one"
    fi
    CONFIRMA=false
    if [ "$estado" != "$antes" ]; then
      if [ "$estado" = fora ]; then
        avisa "🔴 VPS FORA DO AR (nem SSH nem painel respondem, confirmado por duas máquinas do GitHub). Veja o painel da Hostinger; se estiver parada, ligue."
      else
        avisa "🟢 VPS voltou. Confira se os bots subiram (mensagens de 'no ar')."
      fi
      echo "$estado" > estado.txt
    fi
    # GitHub disables scheduled workflows after 60 days without commits: one commit per month
    mes=$(date -u +%Y-%m); [ "$(cat ultimo_mes.txt 2>/dev/null)" = "$mes" ] || echo "$mes" > ultimo_mes.txt
    salva "$estado"
    if [ "$estado" = fora ]; then
      voltas_fora=$((voltas_fora + 1))
      if [ "$voltas_fora" -ge "$TROCA" ] && outra_maquina false; then return 0; fi
    else
      voltas_fora=0
    fi
    sleep "$PAUSA"
  done
}

[ "${BASH_SOURCE[0]}" != "$0" ] || principal
