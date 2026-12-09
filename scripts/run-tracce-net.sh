#!/usr/bin/env bash
# Tracce di una richiesta sotto carico: API con OpenTelemetry verso Grafana LGTM (Tempo),
# k6 per TRACCE_DURATA su un endpoint, poi gli span letti da Tempo e riassunti in JSON.
# Uso: scripts/run-tracce-net.sh <8.0|10.0|11.0> <scala> <zone> [endpoint]   (default /dispatch/before)
# Grafana resta su http://localhost:3000 finché TRACCE_TIENI=1; altrimenti si spegne tutto.
set -euo pipefail
cd "$(dirname "$0")/.."
[ $# -ge 3 ] || { echo "uso: $0 <8.0|10.0|11.0> <scala> <zone> [endpoint]" >&2; exit 2; }
export DOTNET=$1; SCALA=$2; ZONE=$3; EP=${4:-/dispatch/before}
PROGETTO=linq-net
COMPOSE="docker compose -p $PROGETTO -f docker-compose.net.yml --profile tracce"
RETE=${PROGETTO}_default
export OTEL_EXPORTER_OTLP_ENDPOINT="http://lgtm:4318"
export BASE_URL="http://api:8080" VUS=${CARICO_VUS:-20} RAMPA=5s DURATA=${TRACCE_DURATA:-30s}
OUTDIR=${TRACCE_OUT:-results/tracce-net/$(date -u +%Y-%m-%d)/net${DOTNET%%.*}}
mkdir -p "$OUTDIR" && chmod a+w "$OUTDIR"  # k6 nel container non gira con lo stesso utente del runner
[ "${TRACCE_TIENI:-0}" = 1 ] || trap '$COMPOSE down >/dev/null 2>&1 || true' EXIT
CURL="docker run --rm --network $RETE curlimages/curl:8.10.1"

$COMPOSE build -q api
$COMPOSE up -d --wait postgres lgtm
$COMPOSE run --rm --no-deps api --seed "$SCALA" "$ZONE" > "$OUTDIR/seed.txt"
$COMPOSE up -d api
for _ in $(seq 1 60); do $CURL -sf "$BASE_URL/health" >/dev/null 2>&1 && break; sleep 1; done
INIZIO=$(date -u +%s)
docker run --rm -i --network $RETE -v "$PWD":/w -w /w -e BASE_URL -e ENDPOINT="$EP" -e OUT= -e VUS -e RAMPA -e DURATA \
  grafana/k6:2.3.0 run --quiet load/carico.js
sleep 15   # il batch exporter e Tempo hanno bisogno di qualche secondo
FINE=$(date -u +%s)

# Tempo dentro LGTM ascolta sulla 3200: TraceQL per span, nella finestra del giro.
# OTLP su HTTP (4318): in gRPC l'exporter .NET si vedeva chiudere la connessione dal collector.
for nome in "carica dati" "dispatcher before" "dispatcher after" "GET $EP"; do
  q=$(python3 -c "import urllib.parse,sys;print(urllib.parse.quote(sys.argv[1]))" "{name=\"$nome\"}")
  [ "${nome#GET }" != "$nome" ] && q=$(python3 -c "import urllib.parse,sys;print(urllib.parse.quote(sys.argv[1]))" "{kind=server}")
  $CURL -s "http://lgtm:3200/api/search?q=$q&start=$INIZIO&end=$FINE&limit=500&spss=1" > "$OUTDIR/$(echo "$nome" | tr ' /' '--').json" || true
done
python3 - "$OUTDIR" <<'PY'
import json, glob, os, statistics, sys
out = {}
for f in sorted(glob.glob(os.path.join(sys.argv[1], "*.json"))):
    if f.endswith("riepilogo.json"): continue
    try: d = json.load(open(f))
    except Exception: continue
    ms = [int(s["durationNanos"]) / 1e6 for t in d.get("traces", []) for ss in t.get("spanSets", [t.get("spanSet", {})]) for s in ss.get("spans", [])]
    if not ms: continue
    ms.sort()
    out[os.path.basename(f)[:-5]] = {"span": len(ms), "p50_ms": round(statistics.median(ms), 1),
                                     "p95_ms": round(ms[int(0.95 * (len(ms) - 1))], 1), "media_ms": round(statistics.mean(ms), 1)}
json.dump(out, open(os.path.join(sys.argv[1], "riepilogo.json"), "w"), indent=2)
print(json.dumps(out, indent=2))
PY
