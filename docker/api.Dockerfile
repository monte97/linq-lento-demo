# L'API del dispatch in un container. Aggiornare .NET = cambiare DOTNET (8.0 → 10.0 → 11.0):
# cambiano l'immagine di build, quella di esecuzione e il target framework, il codice resta quello.
ARG DOTNET=11.0

FROM mcr.microsoft.com/dotnet/sdk:${DOTNET} AS build
ARG DOTNET
WORKDIR /src
COPY Directory.Build.props ./
COPY src/LinqDeepDive.Domain/ src/LinqDeepDive.Domain/
COPY src/LinqDeepDive.Api/ src/LinqDeepDive.Api/
RUN dotnet publish src/LinqDeepDive.Api/LinqDeepDive.Api.csproj -c Release \
      -p:ApiTfm=net${DOTNET} -p:LinqTfms=net${DOTNET} -f net${DOTNET} -o /app --nologo

FROM mcr.microsoft.com/dotnet/aspnet:${DOTNET}
WORKDIR /app
COPY --from=build /app ./
ENV DOTNET_CLI_TELEMETRY_OPTOUT=1
EXPOSE 8080
ENTRYPOINT ["dotnet", "LinqDeepDive.Api.dll"]
