using System.Reflection;
using System.Text;
using System.Text.Json;

// What the chat model is told before each question (POST /chat and
// /chat/stream; the JSON-only prompts for suggestions and plans carry their
// own instructions):
//  - who it is and what NexusOS can do: the built-in guide (assistant/nexus-guide.md);
//  - the organisation's notes, when a school or company manages the computer
//    (nexusos.managed.nexus.notes, /etc/nexus/organisation-notes.md);
//  - the person's own notes: Markdown or text files in ~/.config/nexusos/assistant
//    (NEXUS_ASSISTANT_NOTES), read on every question, so editing one takes effect at once;
//  - this computer: date, time, machine, memory, the apps set up for each role;
//  - the last few exchanges, so follow-up questions make sense.
// The model runs nothing itself: in /chat/stream it can ask for the fixed,
// validated actions in NexusActions.cs, and anything that changes something
// waits for the person's click.
public sealed record ChatMessage(string Role, string Content);

// Json asks the model for a JSON object (the coding agent's actions).
public sealed record ChatContext(string System, IReadOnlyList<ChatMessage> Earlier, bool Json = false)
{
    public IReadOnlyList<ChatMessage> Messages(string prompt) =>
        [new("system", System), .. Earlier, new("user", prompt)];
}

public sealed class AssistantContextBuilder
{
    // Rough characters per token for English text; only used to stay inside the budget.
    private const double CharsPerToken = 3.5;
    public const int MaxNoteFiles = 20;
    public const int MaxNotesChars = 8000;
    public const int MaxOrganisationNotesChars = 4000;
    public const int MaxEarlierTurns = 3;
    public const int MaxEarlierAnswerChars = 1500;
    public static readonly TimeSpan EarlierWindow = TimeSpan.FromMinutes(30);

    private static readonly Lazy<string> BuiltInGuide = new(() =>
    {
        using var stream = Assembly.GetExecutingAssembly().GetManifestResourceStream("assistant/nexus-guide.md")
            ?? throw new InvalidOperationException("The assistant guide is missing from the build.");
        using var reader = new StreamReader(stream, Encoding.UTF8);
        return reader.ReadToEnd().Trim();
    });

    private readonly ConversationStore _history;
    private readonly InferenceTokenSettings _tokens;
    private readonly string _notesDir;
    private readonly string _desktopApps;
    private readonly string _organisationNotes;
    private readonly TimeProvider _time;

    public AssistantContextBuilder(ConversationStore history, InferenceTokenSettings tokens, IConfiguration config,
        TimeProvider? time = null)
    {
        _history = history;
        _tokens = tokens;
        _time = time ?? TimeProvider.System;
        var configHome = Environment.GetEnvironmentVariable("XDG_CONFIG_HOME");
        if (string.IsNullOrWhiteSpace(configHome))
            configHome = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.UserProfile), ".config");
        _notesDir = config["NEXUS_ASSISTANT_NOTES"] ?? Path.Combine(configHome, "nexusos", "assistant");
        _desktopApps = config["NEXUS_DESKTOP_APPS"] ?? "/etc/nexus/desktop-apps.json";
        _organisationNotes = config["NEXUS_ORGANISATION_NOTES"] ?? "/etc/nexus/organisation-notes.md";
    }

    public static string Guide => BuiltInGuide.Value;

    // reserveChars: room other parts of the request take (the actions' definitions).
    public async Task<ChatContext> BuildAsync(string prompt, CancellationToken ct, int reserveChars = 0)
    {
        var system = new StringBuilder(Guide);
        system.Append("\n\nThis computer\n").Append(Facts());
        var organisation = OrganisationNotes();
        if (organisation.Length > 0)
            system.Append("\n\nNotes from the organisation that manages this computer (follow them; they come before the person's notes)\n")
                  .Append(organisation);
        var notes = Notes();
        if (notes.Length > 0)
            system.Append("\n\nNotes from the person (follow them unless they ask for something unsafe)\n").Append(notes);

        // Whatever is left of the input budget after the guide and the question
        // goes to earlier exchanges, newest first; the oldest are dropped first.
        var budget = (int)(_tokens.Budget.MaxInputTokens * CharsPerToken) - system.Length - prompt.Length - reserveChars;
        var earlier = new List<ChatMessage>();
        var recent = await _history.RecentAsync(MaxEarlierTurns, ct);
        var cutoff = _time.GetUtcNow() - EarlierWindow;
        foreach (var entry in recent.Where(e => e.Timestamp >= cutoff))
        {
            var answer = entry.Answer.Length <= MaxEarlierAnswerChars ? entry.Answer : entry.Answer[..MaxEarlierAnswerChars] + "…";
            budget -= entry.Prompt.Length + answer.Length;
            if (budget < 0) break;
            earlier.InsertRange(0, [new ChatMessage("user", entry.Prompt), new ChatMessage("assistant", answer)]);
        }
        return new ChatContext(system.ToString(), earlier);
    }

    private string Facts()
    {
        var now = _time.GetLocalNow();
        var lines = new List<string>
        {
            $"- Now: {now:dddd d MMMM yyyy, HH:mm} ({TimeZoneInfo.Local.Id})",
            $"- Computer name: {Environment.MachineName}; user: {Environment.UserName}",
            $"- System: {System.Runtime.InteropServices.RuntimeInformation.OSDescription}, " +
                $"{Environment.ProcessorCount} CPU threads, {GC.GetGCMemoryInfo().TotalAvailableMemoryBytes / (1L << 30)} GB memory",
        };
        var apps = DesktopApps();
        if (apps.Length > 0) lines.Add("- Apps set up: " + apps);
        var language = Language(Environment.GetEnvironmentVariable("LANGUAGE"), Environment.GetEnvironmentVariable("LANG"));
        if (language is not null) lines.Add($"- Their language: {language}; answer in it unless they write in another");
        return string.Join("\n", lines);
    }

    // The language this computer is set to (Settings, Language: LANGUAGE, then LANG), by its English
    // name, e.g. "de_DE.UTF-8" is German (Germany); null for English or none, the guide's own language.
    public static string? Language(string? languageList, string? lang)
    {
        var code = (languageList ?? "").Split(':', StringSplitOptions.RemoveEmptyEntries).FirstOrDefault() ?? lang ?? "";
        code = code.Split('.', '@')[0].Replace('_', '-');
        if (code.Length < 2 || code is "C" or "POSIX" || code.StartsWith("en", StringComparison.OrdinalIgnoreCase)) return null;
        try
        {
            var culture = System.Globalization.CultureInfo.GetCultureInfo(code, predefinedOnly: true);
            return culture.EnglishName;
        }
        catch (System.Globalization.CultureNotFoundException)
        {
            return null;
        }
    }

    // /etc/nexus/desktop-apps.json maps orbit roles to desktop entries,
    // for example {"terminal":"kitty","files":"nexus-files"}.
    private string DesktopApps()
    {
        try
        {
            using var doc = JsonDocument.Parse(File.ReadAllText(_desktopApps));
            return string.Join(", ", doc.RootElement.EnumerateObject()
                .Where(p => p.Value.ValueKind == JsonValueKind.String)
                .Select(p => $"{p.Name}: {Clean(p.Value.GetString()!, 80)}"));
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException or JsonException or InvalidOperationException)
        {
            return "";
        }
    }

    // Written by the system's configuration (root), so a link into the store is expected here.
    private string OrganisationNotes()
    {
        try
        {
            if (!File.Exists(_organisationNotes)) return "";
            var body = File.ReadAllText(_organisationNotes).Trim();
            return body.Length <= MaxOrganisationNotesChars ? body : body[..MaxOrganisationNotesChars] + "…";
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException) { return ""; }
    }

    private string Notes()
    {
        if (!Directory.Exists(_notesDir)) return "";
        var text = new StringBuilder();
        try
        {
            foreach (var file in Directory.EnumerateFiles(_notesDir)
                         .Where(f => f.EndsWith(".md", StringComparison.OrdinalIgnoreCase) || f.EndsWith(".txt", StringComparison.OrdinalIgnoreCase))
                         .Order(StringComparer.Ordinal).Take(MaxNoteFiles))
            {
                if (new FileInfo(file).LinkTarget is not null) continue;
                var body = File.ReadAllText(file).Trim();
                if (body.Length == 0) continue;
                text.Append(text.Length > 0 ? "\n\n" : "").Append(body);
                if (text.Length >= MaxNotesChars) break;
            }
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException) { }
        return text.Length <= MaxNotesChars ? text.ToString() : text.ToString(0, MaxNotesChars) + "…";
    }

    private static string Clean(string value, int max)
    {
        var text = new string(value.Where(ch => !char.IsControl(ch)).ToArray());
        return text.Length <= max ? text : text[..max];
    }
}
