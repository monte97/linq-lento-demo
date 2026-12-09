using System.Diagnostics;

namespace LinqDeepDive.Api;

/// <summary>
/// Gli span fatti a mano dentro una richiesta: quanto tempo va nel caricamento
/// dei dati e quanto nel dispatcher. Senza exporter attivo non costano quasi nulla.
/// </summary>
public static class Tracce
{
    public const string Nome = "LinqDeepDive.Api";
    public static readonly ActivitySource Sorgente = new(Nome);
}
