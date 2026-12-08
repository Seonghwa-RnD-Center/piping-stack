# P-No API client examples

Each example calls `POST /pno` on the company P-No API and prints the status, P-No., and Group No. of each material. Every example reads `WELD_PNO_API_URL` for the server address. Without it, the examples use `http://2PMAI.seonghwa.co.kr:8010`.

| Language | File | Run |
|---|---|---|
| Python 3.9+ | [`python/pno_client.py`](python/pno_client.py) | `python pno_client.py A106-B "SA182-F11 CL.2" --edition 2021` |
| C# (.NET 8+) | [`csharp/Program.cs`](csharp/Program.cs) | `dotnet run -- A106-B "SA182-F11 CL.2" --edition 2021` |
| Excel VBA | [`excel-vba/PNoApi.bas`](excel-vba/PNoApi.bas) | Import the module, then use `=PNO(A2, "2021")` or run the macro `PNoFillSelection` |
| TypeScript | [`typescript/pno-client.ts`](typescript/pno-client.ts) | `node pno-client.ts A106-B --edition 2021` (Node.js 22.18+) or `npx tsx pno-client.ts A106-B` |
| JavaScript | [`javascript/pno-client.mjs`](javascript/pno-client.mjs) | `node pno-client.mjs A106-B --edition 2021` (Node.js 18+) |
| PowerShell | [`powershell/pno-client.ps1`](powershell/pno-client.ps1) | `.\pno-client.ps1 -Materials A106-B, "SA182-F11 CL.2" -Edition 2021` |

Leave out the edition to use the latest edition that the server holds. `GET /editions` lists the editions.

## The API in short

Send a request like this one:

```http
POST /pno
Content-Type: application/json

{"materials": ["A106-B", "SA182-F11 CL.2"], "edition": "2021"}
```

The response has this shape. The `parts` array is shortened here:

```json
{
  "edition": "2021",
  "source": {"tag": "bpvc-ix/2021", "commit_sha": "e4251d0..."},
  "results": [
    {"material": "A106-B", "edition": "2021", "status": "MATCH", "p_no": "1", "group_no": "1", "parts": []}
  ]
}
```

`results` holds one entry per material, in the order of the request. Each part in `parts` lists its `candidates`, the table rows that matched, with `line`, `spec_raw`, `grade_raw`, `uns`, `p_no`, and `group_no`.

| `status` | Meaning | `p_no` |
|---|---|---|
| `MATCH` | All matching table rows agree on the P-No. | Set. `group_no` is `null` when the rows disagree on the group |
| `DIRECT` | The string states the P-No. itself, such as `P15E` | Set. No table row supports it |
| `AMBIGUOUS` | The matching rows have different P-No. values | `null` |
| `NOT_FOUND` | No table row matches | `null` |
| `UNPARSED` | The string has no known spec and grade pattern | `null` |

An edition that the server does not hold returns HTTP 422 with a `detail` message.

## Excel notes

- Save the workbook as `.xlsm` after you import `PNoApi.bas`.
- `=PNO(material, [edition], [field])` returns `p_no` by default. Set `field` to `"group_no"` or `"status"` for the other fields. For a status other than `MATCH` or `DIRECT`, the function returns the status text. When the server cannot be reached, it returns `#N/A`.
- The function keeps answers in memory while the workbook is open. Run the macro `PNoClearCache` and press **Ctrl+Alt+F9** to fetch them again.
- `PNoFillSelection` sends one request for the selected MATERIAL cells. It writes the status, P-No., and Group No. into the three columns to the right of the selection, so leave those columns empty.
