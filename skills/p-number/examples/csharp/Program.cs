// Look up QW/QB-422 P-No. and Group No. through the company P-No API.
// Usage: dotnet run -- A106-B "SA182-F11 CL.2" --edition 2021
// Needs the .NET 8 SDK or later. Set WELD_PNO_API_URL to use another server.

using System.Net.Http.Json;
using System.Text.Json.Serialization;

var materials = new List<string>(args);
string? edition = null;
var at = materials.IndexOf("--edition");
if (at >= 0)
{
    edition = materials[at + 1];
    materials.RemoveRange(at, 2);
}

var client = new PnoClient(Environment.GetEnvironmentVariable("WELD_PNO_API_URL") ?? "http://2PMAI.seonghwa.co.kr:8010");
var answer = await client.LookupAsync(materials, edition);
Console.WriteLine($"edition {answer.Edition} ({answer.Source.Tag} @ {answer.Source.CommitSha[..7]})");
foreach (var r in answer.Results)
{
    Console.WriteLine($"{r.Material}\t{r.Status}\tP-No. {r.PNo ?? "-"}\tGroup No. {r.GroupNo ?? "-"}");
}

public sealed class PnoClient(string baseUrl)
{
    private readonly HttpClient _http = new() { BaseAddress = new Uri(baseUrl), Timeout = TimeSpan.FromSeconds(30) };

    /// <summary>POST /pno. Pass edition null to use the latest one.</summary>
    public async Task<PnoAnswer> LookupAsync(IReadOnlyList<string> materials, string? edition = null)
    {
        var response = await _http.PostAsJsonAsync("/pno", new PnoRequest(materials, edition));
        if (!response.IsSuccessStatusCode)
        {
            throw new HttpRequestException($"P-No API {(int)response.StatusCode}: {await response.Content.ReadAsStringAsync()}");
        }
        return (await response.Content.ReadFromJsonAsync<PnoAnswer>())!;
    }
}

public sealed record PnoRequest(
    [property: JsonPropertyName("materials")] IReadOnlyList<string> Materials,
    [property: JsonPropertyName("edition"), JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)] string? Edition);

public sealed record PnoAnswer(
    [property: JsonPropertyName("edition")] string Edition,
    [property: JsonPropertyName("source")] PnoSource Source,
    [property: JsonPropertyName("results")] IReadOnlyList<PnoResult> Results);

public sealed record PnoSource(
    [property: JsonPropertyName("tag")] string Tag,
    [property: JsonPropertyName("commit_sha")] string CommitSha);

public sealed record PnoResult(
    [property: JsonPropertyName("material")] string Material,
    [property: JsonPropertyName("status")] string Status,
    [property: JsonPropertyName("p_no")] string? PNo,
    [property: JsonPropertyName("group_no")] string? GroupNo,
    [property: JsonPropertyName("parts")] IReadOnlyList<PnoPart> Parts);

public sealed record PnoPart(
    [property: JsonPropertyName("text")] string Text,
    [property: JsonPropertyName("status")] string Status,
    [property: JsonPropertyName("p_no")] string? PNo,
    [property: JsonPropertyName("group_no")] string? GroupNo,
    [property: JsonPropertyName("candidates")] IReadOnlyList<PnoCandidate> Candidates);

public sealed record PnoCandidate(
    [property: JsonPropertyName("line")] int Line,
    [property: JsonPropertyName("spec_raw")] string SpecRaw,
    [property: JsonPropertyName("grade_raw")] string? GradeRaw,
    [property: JsonPropertyName("uns")] string? Uns,
    [property: JsonPropertyName("p_no")] string? PNo,
    [property: JsonPropertyName("group_no")] string? GroupNo);
