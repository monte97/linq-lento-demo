# Indagine su .NET 8, 10 e 11 (run 48314166556, 09/12/2026)

Stesso banco del giro di carico (results/carico-net/ci-48307853334/LEGGIMI.md): ubuntu-latest, API con 2 CPU e 4 GB,
seed L con 20 zone, k6 2.3.0. Due giri su runner diversi.

## 1. Con un utente solo, dove va il tempo di /dispatch/before

k6 con 1 VU per 60 s, tracce OpenTelemetry lette da Tempo (500 span per nome).

| .NET | giro | richiesta p50 | carica dati p50 | dispatcher p50 |
|---|---|---|---|---|
| 8 | 1 | 84 ms | 21 ms | 64 ms |
| 8 | 2 | 119 ms | 29 ms | 90 ms |
| 10 | 1 | 55 ms | 18 ms | 37 ms |
| 10 | 2 | 74 ms | 26 ms | 48 ms |
| 11 | 1 | 52 ms | 18 ms | 34 ms |
| 11 | 2 | 73 ms | 25 ms | 48 ms |

Con un utente solo il dispatcher pesa circa tre quarti della richiesta, e da .NET 8 a 10 scende da 64 a 37 ms (giro 1).
Con 20 utenti (giro di carico) la CPU è satura e tutto si mette in coda, caricamento dei dati compreso: per questo lì
«carica dati» sembrava la parte lenta.

## 2. Il GC: DATAS acceso o spento

20 VU, rampa 10 s, 60 s a regime. Sullo stesso runner in fila: .NET 8, 10 (DATAS acceso, il default da .NET 9),
10 con `DOTNET_GCDynamicAdaptationMode=0`, 11 con DATAS spento, di nuovo 8. `versione-fine.json` conferma la
configurazione dopo il carico: server GC, 2 heap, `GCDynamicAdaptationMode` 1 solo nel secondo passo.

### /dispatch/before

| configurazione | giro 1 req/s | giro 1 p50 / p95 ms | giro 2 req/s | giro 2 p50 / p95 ms |
|---|---|---|---|---|
| 1-net8 | 14,9 | 1330 / 1739 | 10,2 | 1901 / 3010 |
| 2-net10 | 26,5 | 756 / 1026 | 19,6 | 1034 / 1312 |
| 3-net10-nodatas | 27,7 | 688 / 1175 | 15,8 | 1279 / 1989 |
| 4-net11-nodatas | 30,5 | 660 / 856 | 20,6 | 958 / 1355 |
| 5-net8 | 12,9 | 1523 / 2369 | 10,8 | 1845 / 2746 |

### /dispatch/after

| configurazione | giro 1 req/s | giro 1 p50 / p95 ms | giro 2 req/s | giro 2 p50 / p95 ms |
|---|---|---|---|---|
| 1-net8 | 69,2 | 292 / 367 | 51,2 | 394 / 492 |
| 2-net10 | 60,0 | 334 / 424 | 47,1 | 430 / 526 |
| 3-net10-nodatas | 76,1 | 265 / 361 | 57,6 | 348 / 464 |
| 4-net11-nodatas | 85,0 | 237 / 303 | 64,7 | 308 / 384 |
| 5-net8 | 67,8 | 298 / 377 | 51,6 | 389 / 484 |

### /coverage/classic

| configurazione | giro 1 req/s | giro 1 p50 / p95 ms | giro 2 req/s | giro 2 p50 / p95 ms |
|---|---|---|---|---|
| 1-net8 | 103,5 | 194 / 241 | 76,5 | 260 / 327 |
| 2-net10 | 85,2 | 238 / 295 | 64,9 | 310 / 383 |
| 3-net10-nodatas | 119,5 | 167 / 210 | 88,8 | 224 / 279 |
| 4-net11-nodatas | 123,6 | 160 / 209 | 89,1 | 223 / 293 |
| 5-net8 | 103,5 | 195 / 239 | 75,4 | 263 / 340 |

- .NET 8 ripetuto a fine giro dà gli stessi numeri: sullo stesso runner la deriva è piccola. Fra runner diversi no
  (il secondo è più lento del 25-30% su tutto), quindi si confronta dentro un giro.
- Con DATAS spento .NET 10 e 11 superano .NET 8 anche sul codice riscritto e su /coverage/classic (+15-25%).
  Con DATAS acceso, il default, su questo carico in 2 CPU vanno più piano di .NET 8.
- Sul codice vecchio (/dispatch/before) l'aggiornamento conta più del GC: da 8 a 10 circa il doppio delle richieste.
