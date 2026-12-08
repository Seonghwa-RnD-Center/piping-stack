---
name: wps-select
description: Pick the WPS No. for weld joints from a project's WPS list through the company WPS API. Takes the project WPS list file (xlsx or xlsm) and, for each joint, the two base metals with thickness in mm, material name, and P-No. when known. The API looks up a missing P-No. from the material name. Returns every WPS in the list whose P-No. pair and thickness range fit the joint, or the reason that none fits. Use when the user asks which WPS to use for a weld joint, or wants WPS Nos. assigned to joints from a WPS list.
allowed-tools: Bash(curl:*)
---

# WPS selection

Take every WPS No. from the WPS API response. Never pick a WPS by reading the list file yourself, and never guess a P-No. or a thickness.

## API

- Base URL: `${WELD_WPS_API_URL:-http://2PMAI.seonghwa.co.kr:8020}`. This is the company server, reachable only from the company network.
- To use a server you run yourself, set `WELD_WPS_API_URL=http://localhost:8020`.
- `POST /wps/match` takes a form with two fields and one optional field. `file` is the project WPS list. `joints` is a JSON array of joints, even for one joint. `edition` is the ASME Section IX edition of Table QW/QB-422 for P-No. lookup, such as `2021`. Leave it out for the latest edition the server holds.

Each joint has two members. Each member has `thickness_mm` and `material`, and `p_no` when the user gives one. When `p_no` is left out, the WPS API gets the P-No. from the material name through the company P-No. API.

```json
[
  {"members": [
    {"thickness_mm": 6.0, "material": "A106-B"},
    {"thickness_mm": 9.0, "material": "A234-WPB"}
  ]},
  {"members": [
    {"p_no": "4", "thickness_mm": 20.0, "material": "A335-P11"},
    {"thickness_mm": 20.0, "material": "A335-P91"}
  ]}
]
```

Write the joints to a UTF-8 file named `joints.json`. Send it with `<`, which sends the file's text as the field value. Do not put the JSON on the command line. Shells on Windows can change quotes and Korean text.

```bash
curl -sS -m 120 "${WELD_WPS_API_URL:-http://2PMAI.seonghwa.co.kr:8020}/wps/match" \
  -F "file=@WPS-LIST.xlsx" -F "joints=<joints.json" -o wps-result.json
```

Add `-F "edition=2021"` only when the user names an edition.

## Procedure

1. Get the path of the project WPS list, an xlsx or xlsm file. If the user did not give one, ask for it.
2. For each joint, collect the two base metals: thickness in mm, material name, and P-No. if the user gives one.
   - If the user gives no P-No., leave `p_no` out. Do not run the `p-number` skill first. The API looks the P-No. up from the material name.
   - Always send the material name. A member with neither `p_no` nor `material` comes back `INVALID`. For P-No. 15E the API reads grade 91 or 92 from the material name, as in `A335-P91` or `SA182-F92`.
   - If the user gives a pipe schedule instead of a wall thickness, ask for the thickness in mm. Do not look it up from memory. You may convert inches at 25.4 mm per inch. Say that you converted.
3. Write `joints.json` in the user's joint order. `joint_no` in the response is the position in this array, starting at 1.
4. Run the curl command above. Save the response next to the WPS list file, and give its path.
5. Answer in the format below.

## Answer format

First give `list.sheet` and `list.rows`. If `pno` is not null, give `pno.edition` and `pno.source.tag`, the QW/QB-422 edition used for P-No. lookup. If `list.problems` is not empty, show a table with Row, WPS No., and Reason, and say that the API did not use those rows.

Then give one section per joint. Head it with the joint number, `p_nos`, and `status`. Under the heading, show `members`.

| Material | Thickness (mm) | P-No. | Source |
|---|---|---|---|
| `material` | `thickness_mm` | `p_no` | `input`, or `pno-api` with `pno_status` |

A P-No. from `pno-api` came from the material name, not from the user. Say so once when any member has it.

For `MATCH`, show one row per candidate.

| WPS No. | Rev. | PQR | Process | PWHT | PWHT range (°C) | Thickness range (mm) | Remark |
|---|---|---|---|---|---|---|---|
| `wps_no` | `rev` | `pqr` | `process` | `pwht` as Y or N | `pwht_range` | `thk_min` to `thk_max` | `remark` |

- Show every candidate. Candidates differ in process, PWHT, or thickness range. Do not pick one. If the user states the process or whether PWHT is done, point out the candidates that fit it, and still show them all.
- For each candidate with `review: true`, quote `remark` exactly as the API returns it. Then judge it against this joint's two material names, under the label "Claude's reading (a person must confirm)". For example, the remark is "Not for TP347" and both members are A312-TP304, so the restriction does not seem to apply. Name the material and the words of the remark that your reading rests on. If the remark is unclear, say so.
- Never drop a candidate because of your reading of a remark.
- Each candidate and each `ranges` entry also has `sheet`. It holds the seven values of the WPS list's 변환 block (columns A to G): `wps_no`, `pwht`, `thickness_s`, `thickness_l`, `p_no_1`, `p_no_2`, and `code`. `p_no_1` and `p_no_2` are strings in the order the WPS No. code gives them, so they can differ from the sorted `p_nos`. Use `sheet` when the user wants the values as the list sheet shows them.

| `status` | Meaning | What to show |
|---|---|---|
| `MATCH` | One or more WPS in the list fit the P-No. pair and both thicknesses. | The candidate table. |
| `NO_PNO_PAIR` | The list has no WPS for this P-No. pair. | `message`. |
| `THICKNESS_OUT_OF_RANGE` | The list has WPS for this pair, but no thickness range holds both members. | A table of `ranges` with WPS No., process, PWHT, and range, and the member thickness that falls outside. |
| `INVALID` | The API could not read this joint. Examples are an unknown P-No., a P-No. 15E material without grade 91 or 92, a member with neither P-No. nor material, and a material whose P-No. lookup ended in `AMBIGUOUS`, `NOT_FOUND`, or `UNPARSED` (`pno_status` in `members`). | `message`. Ask the user to correct the input. For a failed P-No. lookup, a person must review the material. Offer the `p-number` skill to see its candidates, or ask the user for the P-No. and send it as `p_no`. |

Every status other than `MATCH` means that no WPS in the list fits the joint. Say so plainly.

The API requires both members to be inside the WPS thickness range, based on ASME BPVC Section IX QW-202.4 (2025 edition). The list has no PQR coupon thickness, so the API does not apply the QW-202.4(b) rule that can lift the upper limit for the thicker member. When only the thicker member is above every range, tell the user that a person can check the PQR coupon thickness against QW-202.4(b).

## Errors

| Response | What to tell the user |
|---|---|
| Connection fails | Check that you are on the company network and that the WPS API server is running. |
| 400 | Show `detail`. If it names the file type, the WPS list must be an xlsx or xlsm file. If it says that a part exceeded the maximum size, `joints.json` is over 1 MB. Send the joints in batches of 2,000 or fewer, and add each batch's offset to `joint_no`. |
| 422 | Show `detail`. It names the problem: `joints` is not a JSON array, the file is not a readable workbook, the sheet has no `WPS.NO` header or lacks a needed column, or the P-No. API does not hold the requested `edition` (the detail lists the editions it holds). |
| 502 | The WPS API could not reach the company P-No. API, which it needs for members without `p_no`. Show `detail`. Ask the user to check the P-No. API server, or to give the P-No. of every member so that no lookup is needed. |
