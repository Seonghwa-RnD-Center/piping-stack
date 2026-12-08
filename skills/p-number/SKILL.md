---
name: p-number
description: Look up the P-No. and Group No. of a base metal in ASME BPVC Section IX Table QW/QB-422 through the company P-No API. Takes BOM MATERIAL strings (A234-WPB, SA182-F11 CL.2) and an optional code edition, and shows the edition, status, P-No., and Group No. for each material. Use when the user asks for a P-No., P-Number, Group No., QW-422, or the base metal grouping of a material.
allowed-tools: Bash(curl:*)
---

# P-No. lookup

Take every P-No. and Group No. from the P-No API response. Never fill one in from memory or by guessing.

## API

- Base URL: `${WELD_PNO_API_URL:-http://2PMAI.seonghwa.co.kr:8010}`. This is the company server (IP `10.10.21.61`), reachable only from the company network.
- To use a server you run yourself, set `WELD_PNO_API_URL=http://localhost:8010`.
- For several materials, send one POST request.

```bash
curl -sS -X POST "${WELD_PNO_API_URL:-http://2PMAI.seonghwa.co.kr:8010}/pno" \
  -H 'Content-Type: application/json' \
  -d '{"materials": ["A106-B", "A234-WPB"], "edition": "2021"}'
```

- For one material, a GET request also works.

```bash
curl -sS -G "${WELD_PNO_API_URL:-http://2PMAI.seonghwa.co.kr:8010}/pno" \
  --data-urlencode "material=SA182-F11 CL.2" \
  --data-urlencode "edition=2021"
```

- `GET /editions` lists the editions the server holds.

## Procedure

1. Take the MATERIAL strings and the edition from the user's request. If the user names no edition, leave out `edition`. The API then uses the latest edition and states it in the response.
2. Run the curl command above.
3. A 422 response means the server does not hold that edition. Show `detail` as it is. Do not retry with another edition.
4. If the connection fails, tell the user to check that they are on the company network and that the company P-No API server is running. The backend repository's `pno-api/README.md` explains how to install and restart the server.

## Answer format

First state the response's `edition` and the data source: `source.tag` and the first 7 characters of `source.commit_sha`. Then show one table row per material.

| MATERIAL | Status | P-No. | Group No. | Basis |
|---|---|---|---|---|
| `material` | `status` | `p_no` | `group_no` | `spec_raw` `grade_raw` (line `line`) |

- In the Basis column, give the candidate row's `spec_raw`, `grade_raw`, and `line`.
- If `group_no` is `null`, write "candidates disagree". Never leave the cell empty.
- If `parts` has two or more entries, add one row for each part.
- For a material with status `AMBIGUOUS`, `NOT_FOUND`, or `UNPARSED`, write "needs human review". If it has candidate rows, also show their spec, grade, UNS, P-No., Group No., product form, and thickness range.
- `DIRECT` means the BOM states the P-No. itself. Say that no table row supports it.

## Client code

If the user wants to call the API from their own code, start from the examples in `examples/`. That folder has Python, C#, Excel VBA, TypeScript, JavaScript, and PowerShell clients, and `examples/README.md` describes the response fields.

## Raw BOM text

The company BOM conversion API (`/convert`) turns a raw BOM string into its MATERIAL field. This skill does not call the BOM conversion API. When the user gives converted MATERIAL values, look them up in the P-No API only.
