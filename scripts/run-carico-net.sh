#!/usr/bin/env bash
# Giro di carico sul servizio in container, su una versione di .NET.
# Uso: scripts/run-carico-net.sh <8.0|10.0|11.0> <scala> <zone>     (es. scripts/run-carico-net.sh 8.0 L 20)
# Stesso k6 (load/carico.js), stessi 20 utenti, stesso database: cambia solo l'immagine dell'API.
# Riepiloghi in results/carico-net/<CARICO_GIRO o data>/net<versione>/<endpoint>.json.
#   CARICO_VUS (20), CARICO_RAMPA (10s), CARICO_DURATA (60s), CARICO_PAUSA (10), CARICO_RISCALDA (5s)
#   CARICO_ENDPOINTS: solo questi endpoint; DOTNET_GCDynamicAdaptationMode passa all'API se impostata
#   API_CPUS (4), API_MEM (4g): limiti del container dell'API, uguali per le due versioni
set -euo pipefail
cd "$(dirname "$0")/.."
[ $# -eq 3 ] || { echo "uso: $0 <8.0|10.0|11.0> <scala> <zone>" >&2; exit 2; }
export DOTNET=$1; SCALA=$2; ZONE=$3
PROGETTO=linq-net
COMPOSE="docker compose -p $PROGETTO -f docker-compose.net.yml"
RETE=${PROGETTO}_default
K6="docker run --rm -i --network $RETE -v $PWD:/w -w /w -e BASE_URL -e ENDPOINT -e OUT -e VUS -e RAMPA -e DURATA grafana/k6:2.3.0"
CURL="docker run --rm --network $RETE curlimages/curl:8.10.1"
export BASE_URL="http://api:8080"
export VUS=${CARICO_VUS:-20} RAMPA=${CARICO_RAMPA:-10s} DURATA=${CARICO_DURATA:-60s}
PAUSA=${CARICO_PAUSA:-10}; RISCALDA=${CARICO_RISCALDA:-5s}
OUTDIR=${CARICO_OUT:-results/carico-net/${CARICO_GIRO:-$(date -u +%Y-%m-%d)}/net${DOTNET%%.*}}
case $DOTNET in
  8.0|10.0) ENDPOINTS="/coverage/classic /dispatch/before /dispatch/after" ;;
  11.0) ENDPOINTS="/coverage/classic /coverage/modern /coverage/db /dispatch/before /dispatch/after" ;;
  *) echo "versione non prevista: $DOTNET" >&2; exit 2 ;;
esac
ENDPOINTS=${CARICO_ENDPOINTS:-$ENDPOINTS}
mkdir -p "$OUTDIR" && chmod a+w "$OUTDIR"  # k6 nel container non gira con lo stesso utente del runner
trap '$COMPOSE logs api > "$OUTDIR/api.log" 2>&1 || true; $COMPOSE down >/dev/null 2>&1 || true' EXIT

$COMPOSE build -q api
$COMPOSE up -d --wait postgres
$COMPOSE run --rm --no-deps api --seed "$SCALA" "$ZONE" | tee "$OUTDIR/seed.txt"
$COMPOSE up -d api
for _ in $(seq 1 60); do $CURL -sf "$BASE_URL/health" >/dev/null 2>&1 && break; sleep 1; done
$CURL -sf "$BASE_URL/version" | tee "$OUTDIR/versione.json"; echo

{
  echo "scala $SCALA, zone $ZONE, immagine linq-dispatch:$DOTNET"
  date -u +"inizio %Y-%m-%dT%H:%M:%SZ"
  echo "commit $(git rev-parse --short HEAD)$(git diff --quiet || echo ' (modifiche locali)')"
  echo "vus $VUS, rampa $RAMPA, regime $DURATA, pausa ${PAUSA}s, riscaldamento $RISCALDA per endpoint"
  echo "api: cpus ${API_CPUS:-4}, memoria ${API_MEM:-4g}, DOTNET_GCDynamicAdaptationMode=${DOTNET_GCDynamicAdaptationMode:-(default)}"
  echo "k6 $($K6 version 2>/dev/null | head -1)"
  docker info --format 'docker {{.ServerVersion}}, {{.OSType}}/{{.Architecture}}, {{.NCPU}} cpu, {{.MemTotal}} byte'
  uname -srm
} > "$OUTDIR/ambiente.txt"

for ep in $ENDPOINTS; do
  echo "--- riscaldamento $ep"
  ENDPOINT=$ep OUT= RAMPA=1s DURATA=$RISCALDA $K6 run --quiet load/carico.js >/dev/null || { echo "riscaldamento fallito su $ep" >&2; exit 1; }
done

esito=0; primo=1
for ep in $ENDPOINTS; do
  [ $primo -eq 1 ] || sleep "$PAUSA"; primo=0
  nome=$(echo "${ep#/}" | tr / -)
  echo "=== net$DOTNET $ep $(date -u +%H:%M:%S)"
  ENDPOINT=$ep OUT="$OUTDIR/$nome.json" $K6 run --quiet load/carico.js || { echo "SOGLIA SUPERATA o errore su $ep" >&2; esito=1; }
done
$CURL -sf "$BASE_URL/version" > "$OUTDIR/versione-fine.json" || true   # il GC dopo il carico (con DATAS gli heap cambiano)
date -u +"fine %Y-%m-%dT%H:%M:%SZ" >> "$OUTDIR/ambiente.txt"
exit $esito
