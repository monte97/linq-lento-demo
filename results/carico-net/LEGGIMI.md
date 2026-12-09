# Carico in container, .NET 8 / 10 / 11

`2026-12-09-mac-giro-1` e `-giro-2`: MacBook Air M5 (senza ventola), Docker Desktop, API limitata a 4 CPU e 4 GB.
Scartati come misura: lo stesso endpoint sulla stessa versione cambia fino a 3 volte fra un giro e l'altro
(`/dispatch/before` su .NET 8: 44 e 24 req/s; su .NET 11: 39 e 78 req/s). Restano come prova che il banco serve.
Le misure buone vengono da `.github/workflows/carico-net.yml` (ubuntu-latest, due giri).
