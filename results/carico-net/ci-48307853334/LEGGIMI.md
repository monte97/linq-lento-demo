# Carico e tracce su .NET 8, 10 e 11 (run 48307853334, 09/12/2026)

Runner `ubuntu-latest` di GitHub (4 vCPU AMD EPYC 9V74, 16 GB), un giro per runner, due giri.
API in container con 2 CPU e 4 GB; seed scala L, 20 zone; k6 2.3.0, 20 VU, rampa 10 s, 60 s a regime.
Le tre versioni girano una dopo l'altra sullo stesso runner (8, poi 10, poi 11).

I JSON di k6 in `netN/` sono ricostruiti dal log del job: k6 nel container non poteva scrivere nella
cartella del runner (permesso negato) e ha stampato il riepilogo solo a schermo. I valori sono quelli
del log, riga per riga. Corretto negli script per i giri successivi.

## Carico da fuori (k6)

| endpoint | .NET | giro 1 req/s | giro 2 req/s | p50 ms (g1 / g2) | p95 ms (g1 / g2) |
|---|---|---|---|---|---|
| /dispatch/before | 8 | 9,9 | 14,6 | 2008 / 1344 | 3098 / 2033 |
| /dispatch/before | 10 | 27,4 | 19,6 | 743 / 1011 | 937 / 1571 |
| /dispatch/before | 11 | 24,7 | 25,1 | 802 / 792 | 1137 / 1098 |
| /dispatch/after | 8 | 62,3 | 67,3 | 322 / 299 | 432 / 381 |
| /dispatch/after | 10 | 54,0 | 53,4 | 373 / 374 | 474 / 494 |
| /dispatch/after | 11 | 52,9 | 56,3 | 377 / 356 | 491 / 457 |
| /coverage/classic | 8 | 103,1 | 102,0 | 195 / 197 | 239 / 243 |
| /coverage/classic | 10 | 75,7 | 74,6 | 267 / 272 | 337 / 339 |
| /coverage/classic | 11 | 75,8 | 76,4 | 267 / 266 | 343 / 345 |
| /coverage/modern | 11 | 73,7 | 69,1 | 275 / 284 | 357 / 478 |
| /coverage/db | 11 | 2309 | 2321 | 8 / 8 | 16 / 16 |

Zero errori in tutte le prove.

## Tracce (30 s di carico su /dispatch/before, 500 span per nome)

| span | .NET | p50 ms (g1 / g2) | p95 ms (g1 / g2) |
|---|---|---|---|
| richiesta intera | 8 | 894 / 949 | 1532 / 1821 |
| carica dati | 8 | 706 / 754 | 1329 / 1378 |
| dispatcher before | 8 | 188 / 195 | 391 / 516 |
| richiesta intera | 10 | 589 / 630 | 849 / 900 |
| carica dati | 10 | 504 / 517 | 770 / 722 |
| dispatcher before | 10 | 72 / 82 | 210 / 304 |
| richiesta intera | 11 | 595 / 736 | 895 / 1694 |
| carica dati | 11 | 518 / 588 | 736 / 1372 |
| dispatcher before | 11 | 80 / 151 | 259 / 424 |

## Cosa dicono

- /dispatch/before: da .NET 8 a 10 la richiesta va circa il doppio più veloce; da 10 a 11 niente.
- Su .NET 8 lo stesso endpoint cambia del 40% fra i due runner (2008 contro 1344 ms di p50): i numeri vanno letti come ordini di grandezza.
- Con 20 utenti insieme il tempo della richiesta sta quasi tutto in «carica dati», non nel dispatcher.
- /coverage/classic e /dispatch/after su .NET 8 sono più veloci che su 10 e 11, in entrambi i giri. Non ancora spiegato.
