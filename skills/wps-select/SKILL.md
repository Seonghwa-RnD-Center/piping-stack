---
name: wps-select
description: Pick the WPS No. for weld joints from a project's WPS list through the company WPS API. Takes the project WPS list file (xlsx or xlsm) and, for each joint, the two base metals with P-No., thickness in mm, and material name. Returns every WPS in the list whose P-No. pair and thickness range fit the joint, or the reason that none fits. Use when the user asks which WPS to use for a weld joint, or wants WPS Nos. assigned to joints from a WPS list.
allowed-tools: Bash(curl:*)
---

# WPS selection

Take every WPS No. from the WPS API response. Never pick a WPS by reading the list file yourself, and never guess a P-No. or a thickness.

## API

- Base URL: `${WELD_WPS_API_URL:-http://2PMAI.seonghwa.co.kr:8020}`. This is the company server, reachable only from the company network.
- To use a server you run yourself, set `WELD_WPS_API_URL=http://localhost:8020`.
- `POST /wps/match` takes a form with two fields. `file` is the project WPS list. `joints` is a JSON array of joints, even for one joint.

Each joint has two members. Each member has `p_no`, `thickness_mm`, and `material`.

```json
[
  {"members": [
    {"p_no": "1", "thickness_mm": 6.0, "material": "A106-B"},
    {"p_no": "1", "thickness_mm": 9.0, "material": "A234-WPB"}
  ]},
  {"members": [
    {"p_no": "15E", "thickness_mm": 20.0, "material": "A335-P91"},
    {"p_no": "15E", "thickness_mm": 20.0, "material": "A335-P92"}
  ]}
]
```

Write the joints to a UTF-8 file named `joints.json`. Send it with `<`, which sends the file's text as the field value. Do not put the JSON on the command line. Shells on Windows can change quotes and Korean text.

```bash
curl -sS -m 120 "${WELD_WPS_API_URL:-http://2PMAI.seonghwa.co.kr:8020}/wps/match" \
  -F "file=@WPS-LIST.xlsx" -F "joints=<joints.json" -o wps-result.json
```

## Procedure

1. Get the path of the project WPS list, an xlsx or xlsm file. If the user did not give one, ask for it.
2. For each joint, collect the two base metals: P-No., thickness in mm, and material name.
   - If the user gives material names but no P-No., get each P-No. with the `p-number` skill first. Use a P-No. only from a `MATCH` or `DIRECT` result. Leave out a joint whose material gets another status, and tell the user why.
   - Always send the material name. For P-No. 15E the API reads grade 91 or 92 from it, as in `A335-P91` or `SA182-F92`.
   - If the user gives a pipe schedule instead of a wall thickness, ask for the thickness in mm. Do not look it up from memory. You may convert inches at 25.4 mm per inch. Say that you converted.
3. Write `joints.json` in the user's joint order. `joint_no` in the response is the position in this array, starting at 1.
4. Run the curl command above. Save the response next to the WPS list file, and give its path.
5. Answer in the format below.

## Answer format

First give `list.sheet` and `list.rows`. If `list.problems` is not empty, show a table with Row, WPS No., and Reason, and say that the API did not use those rows.

Then give one section per joint. Head it with the joint number, both members (material and thickness), `p_nos`, and `status`.

For `MATCH`, show one row per candidate.

| WPS No. | Rev. | PQR | Process | PWHT | PWHT range (°C) | Thickness range (mm) | Remark |
|---|---|---|---|---|---|---|---|
| `wps_no` | `rev` | `pqr` | `process` | `pwht` as Y or N | `pwht_range` | `thk_min` to `thk_max` | `remark` |

- Show every candidate. Candidates differ in process, PWHT, or thickness range. Do not pick one. If the user states the process or whether PWHT is done, point out the candidates that fit it, and still show them all.
- For each candidate with `review: true`, quote `remark` exactly as the API returns it. Then judge it against this joint's two material names, under the label "Claude's reading (a person must confirm)". For example, the remark is "Not for TP347" and both members are A312-TP304, so the restriction does not seem to apply. Name the material and the words of the remark that your reading rests on. If the remark is unclear, say so.
- Never drop a candidate because of your reading of a remark.

| `status` | Meaning | What to show |
|---|---|---|
| `MATCH` | One or more WPS in the list fit the P-No. pair and both thicknesses. | The candidate table. |
| `NO_PNO_PAIR` | The list has no WPS for this P-No. pair. | `message`. |
| `THICKNESS_OUT_OF_RANGE` | The list has WPS for this pair, but no thickness range holds both members. | A table of `ranges` with WPS No., process, PWHT, and range, and the member thickness that falls outside. |
| `INVALID` | The API could not read this joint. Examples are an unknown P-No. and a P-No. 15E material without grade 91 or 92. | `message`. Ask the user to correct the input. |

Every status other than `MATCH` means that no WPS in the list fits the joint. Say so plainly.

The API requires both members to be inside the WPS thickness range, based on ASME BPVC Section IX QW-202.4 (2025 edition). The list has no PQR coupon thickness, so the API does not apply the QW-202.4(b) rule that can lift the upper limit for the thicker member. When only the thicker member is above every range, tell the user that a person can check the PQR coupon thickness against QW-202.4(b).

## Errors

| Response | What to tell the user |
|---|---|
| Connection fails | Check that you are on the company network and that the WPS API server is running. |
| 400 | Show `detail`. If it names the file type, the WPS list must be an xlsx or xlsm file. If it says that a part exceeded the maximum size, `joints.json` is over 1 MB. Send the joints in batches of 2,000 or fewer, and add each batch's offset to `joint_no`. |
| 422 | Show `detail`. It names the problem: `joints` is not a JSON array, the file is not a readable workbook, or the sheet has no `WPS.NO` header or lacks a needed column. |
