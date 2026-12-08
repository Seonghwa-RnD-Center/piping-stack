---
name: bom-convert
description: Convert customer BOM descriptions (raw piping material text) into the 9 standard fields ITEM, MATERIAL, SIZE1, SIZE2, THK1, THK2, CLASS, TYPE, and REMARK through the company BOM conversion API. The API looks each description up in the company mapping DB and infers the descriptions it does not hold. Takes an xlsx, xlsm, csv, tsv, txt, or json file, or a pasted list of descriptions. Use when the user asks to convert, standardize, or clean up a BOM, or to fill BOM fields from raw descriptions.
allowed-tools: Bash(curl:*)
---

# BOM description conversion

Take every field value from the BOM conversion API response. Never read a description and fill in the fields yourself. The API sends each description to Claude with the same instruction and the same mapping DB examples, so its results stay consistent.

## API

- Base URL: `${WELD_BOM_API_URL:-http://2PMAI.seonghwa.co.kr:8000}`. This is the company server, reachable only from the company network.
- To use a server you run yourself, set `WELD_BOM_API_URL=http://localhost:8000`.
- The server handles one request at a time. A large job can take minutes, so give curl `-m 3600`.

For a file, send it as the form field `file`. Add `sheet` or `column` only when the user names them.

```bash
curl -sS -m 3600 "${WELD_BOM_API_URL:-http://2PMAI.seonghwa.co.kr:8000}/convert/file" \
  -F "file=@BOM.xlsx" -F "dry_run=true" -o result.json
```

For descriptions in the conversation, send a JSON list.

```bash
curl -sS -m 3600 -X POST "${WELD_BOM_API_URL:-http://2PMAI.seonghwa.co.kr:8000}/convert" \
  -H 'Content-Type: application/json' \
  -d '{"rows": ["ELBOW 90 LR 3\" SCH80 BW A234-WPB SMLS", "TEE EQUAL 2\" SCH40 BW A234-WPB"], "dry_run": true}' \
  -o result.json
```

Optional fields, in the JSON body or as form fields: `dry_run`, `no_infer`, `model`, `effort`, `batch_size` (1 to 200), and `workers` (1 to 8). Leave them out unless the user asks.

## Procedure

1. Confirm the input file, or collect the descriptions. If the file's description column is not named `original`, `description`, `desc`, or `원문`, ask for the column header.
2. Run with `dry_run=true`. Tell the user `meta.infer_targets` and `meta.estimated_calls`. Inference spends the usage limit of the server's Claude account. Each call takes 20 to 30 seconds.
3. If the user agrees, run the same request without `dry_run`. Save the response to a JSON file next to the input file, and give its path.
4. Summarize `meta.counts`, `meta.sources`, and the number of rows where `review` is `true`.
5. If the user wants only the mapping DB values, send `no_infer=true` instead. That makes no Claude calls.

## Errors

| Response | What to tell the user |
|---|---|
| Connection fails | Check that you are on the company network and that the BOM conversion API server is running. |
| 400 | The file type is not supported. Use xlsx, xlsm, csv, tsv, txt, or json. |
| 422 | Show `detail`. It names the bad field, or the sheet or column that was not found. |
| 502 | Show `detail`. Tell the user to pass it to the server owner. |
| Many rows are `FAIL` | The server's usage limit may be reached. Show `note` and suggest trying again later. |

## Response

`meta` holds the run summary. `rows` holds one entry per non-empty input line.

- `no` is the input line number. In a file with a header row, the line after the header is 1.
- `fields` holds the 9 values. It is `null` for `CODE_ONLY`, `FAIL`, and `SKIPPED`.
- `source` is `DB` (from the mapping DB), `LLM` (inferred by Claude), or `NONE` (no value).
- `review: true` means a person must check the row before using it.

| `status` | Meaning | `review` |
|---|---|---|
| `HIT` | The mapping DB holds the same description. | `false` |
| `HIT_NORM` | A DB description differs only in case, spaces, or spaces around punctuation. It is in `db_original`. | `false` |
| `HIT_ANGLE` | A DB description differs only by a separate angle part such as `, 90.0°`. Its values are used. | `true` |
| `AMBIGUOUS` | Several DB descriptions match with different values. The first one's values are used. | `true` |
| `LLM` | Claude inferred the values. `note` names the most similar DB description. | `true` |
| `CODE_ONLY` | The description is only a part code, such as `PR000646`. Not inferred. | `true` |
| `FAIL` | Inference failed. `note` gives the reason. | `true` |
| `SKIPPED` | Not inferred because of `dry_run` or `no_infer`. | `true` |

When you show results in the conversation, give one table row per description with `no`, `original`, `status`, and the 9 fields. Mark every row where `review` is `true`. For a large file, show the summary and the rows that need review, and point to the saved JSON for the rest.

The API never writes results back to the mapping DB.
