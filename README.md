# vigia-vps

External watchdog: every 2 minutes GitHub Actions tests whether the VPS answers (TCP connection), and sends a Telegram message when it goes down and when it comes back. It exists because every alert of the bots runs inside the VPS itself; if the VPS goes down, those alerts go down with it.

Secrets (never in the code): `VPS_ALVO`, `TG_TOKEN`, `TG_CHAT`.

An outage seen by one runner is confirmed by a second run, on another machine, before the alert goes out. `bash teste.sh` checks that logic offline.
