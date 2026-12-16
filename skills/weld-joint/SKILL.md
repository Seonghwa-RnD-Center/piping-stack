---
name: weld-joint
description: Build the shop weld joint list of each SPOOL (Joint No., BOM Part-1, BOM Part-2, Weld Type) from a FAB ISO drawing through the company joint API. Claude transcribes what the drawing prints (material list, cut pipe pieces, weld balloons) into the API's transcript form, adds the SPOOL MBOM rows when the user has them, and the API picks the MBOM part numbers, the weld types, and the joint numbering. Use when the user gives a FAB ISO drawing and asks for its weld joint list, its weld table, or the part numbers and weld type of each joint.
allowed-tools: Bash(curl:*)
---

# Weld joint list from a FAB ISO drawing

Take every Joint No., Part-1, Part-2, and Weld Type from the joint API response. Transcribe only what the drawing prints. Never pick an MBOM part number, a weld type, or a joint number yourself, and never fill in a missing value with a guess.

## API

- Base URL: `${WELD_JOINT_API_URL:-http://2PMAI.seonghwa.co.kr:8040}`. This is the company server, reachable only from the company network.
- To use a server you run yourself, set `WELD_JOINT_API_URL=http://localhost:8040`.
- `POST /joints/build` takes a JSON body with `profile`, `transcript`, and the optional `mbom`. It returns `rows` and `skipped`.
- `GET /schema/fab-transcript` returns the JSON Schema of `transcript`. Its field names are the current form. When this skill and the schema differ, follow the schema.
- `GET /health` returns `{"status": "ok"}`.

```bash
curl -sS -m 30 "${WELD_JOINT_API_URL:-http://2PMAI.seonghwa.co.kr:8040}/schema/fab-transcript" -o fab-transcript.schema.json
```

Write the request body to a UTF-8 file named `joint-request.json`. Send it with `--data-binary @joint-request.json`. Do not put the JSON on the command line. Shells on Windows can change quotes, the `"` in sizes, and Korean or Japanese text.

```bash
curl -sS -m 120 "${WELD_JOINT_API_URL:-http://2PMAI.seonghwa.co.kr:8040}/joints/build" \
  -H "Content-Type: application/json" --data-binary @joint-request.json \
  -o joint-result.json -w "HTTP %{http_code}\n"
```

`-w` prints the HTTP status. For any status other than 200, `joint-result.json` holds the error `detail`.

## Request

```json
{
  "profile": "balloon",
  "transcript": {"schema_version": "1", "iso": "ISO-0001", "...": "see Transcript"},
  "mbom": {
    "ISO-0001_SP1": [
      {"part_no": "1", "item": "PIPE-SMLS", "material": "A106-B", "size1": "4\"", "qty": 2500, "end_type": "A-A"},
      {"part_no": "2", "item": "90D LR ELBOW", "material": "A234-WPB", "size1": "4\"", "end_type": "BW"}
    ]
  }
}
```

### Profile

The list style of the joint numbers differs by project. The drawing and the MBOM cannot tell the styles apart, so ask the user which one the project uses. Do not choose one yourself. A wrong profile can get most rows of a drawing wrong.

| `profile` | Joint numbers |
|---|---|
| `balloon` | The shop weld balloon number as printed. No row for a field weld. Threaded plugs get `T1`, `T2` ... per SPOOL. |
| `j-suffix` | `J` + two-digit balloon number. A field weld on the SPOOL's own P91 or P92 pipe gets `EP01` ... An attachment weld with no balloon gets the number before it + `A`, `B` ... With a unit note, each unit gets its own rows under `01-`, `02-` ... |
| `balloon-ep` | The shop weld number as printed. A field weld on the SPOOL's own pipe gets `EP01` ..., whatever the material. SPOOL numbers are named after the drawing. No `T` rows. |
| `balloon-gasket` | As `balloon`, and a `T` row pairs the plug with the gasket ring listed right after it in the MBOM. |
| `balloon-blind` | As `balloon`, a SPOOL of blind flanges alone gets one `N/A` row, and no `T` rows. |

Every profile adds one `N/A` row on the main pipe of a SPOOL that has no run weld (BW, or SW away from flanges and branch fittings).

### MBOM

`mbom` maps each SPOOL number to that SPOOL's MBOM rows. Use the SPOOL numbers of the company list (`Spool No.` column), such as `ISO-0001_SP1`.

| Field | MBOM column (`PPG_DRAWING_MBOM_LIST`) |
|---|---|
| `part_no` | `Part No.` |
| `item` | `품명` |
| `material` | `재질` |
| `size1`, `size2` | `규격-1`, `규격-2` |
| `thick1` | `Thick-1` |
| `end_type` | `End Type` |
| `qty` | `Q'TY[mm/EA]`, a number. Pipe rows hold the cut length in mm. |
| `remark2` | `비고-2`. Holds support numbers and elbow cut angles such as `TO 30DEG.`. |

Copy every row of each SPOOL of the drawing, values as printed. Read an xlsx with a tool that reads cells, such as Python with openpyxl. Do not retype it from a screenshot.

Without `mbom`, the API gives Joint No. and Weld Type only. Every row comes back `UNRESOLVED` with no part numbers, and there are no `T` rows. A SPOOL that has only blind flanges, or that the MBOM does not list, still gets rows. Weld types that need the MBOM End Type or support number (slip-on and socket weld flanges, support stub pipes) can come out wrong. Tell the user these limits when they have no MBOM.

## Transcript

Transcribe one drawing per request. Read the drawing with the Read tool. For a PDF, read every page. Copy values as printed.

### Top level

| Field | Value |
|---|---|
| `schema_version` | `"1"` |
| `iso` | The drawing (ISO) number as printed. |
| `units` | When the quantity note names several units, such as `TWO (2) UNIT ... UNIT 01 & 02`, their numbers: `["01", "02"]`. Otherwise `[]`. |
| `nps_unit` | `"mm"` when the material list's NPS column is DN in mm, otherwise `"in"`. |
| `spools` | `[{"id": ...}]`, each SPOOL number as printed. A drawing that prints no SPOOL uses its drawing number as the one SPOOL id. |
| `items` | Material list rows: `pt_no`, `description`, `nps`, `qty` (as printed), `section` (`fabrication` or `erection`), and `ident` when the list has an Ident Number column. |
| `pipe_pieces` | Pipe pieces, below. |
| `welds` | One entry per weld balloon, below. |
| `attachments` | Attachments welded on with no balloon of their own, below. |
| `notes` | Where the reading is uncertain, and why. |

`description` joins the printed columns of the row (name, material, rating, dimension, end type) with `, `. `ident` decides FIL or GW for a FLAT LUG, so copy it whenever the list prints one.

### Pipe pieces

One pipe length inside one SPOOL, between two welds or a weld and a pipe end. One PT NO of pipe is cut into several pieces, and the MBOM lists each cut as its own part, so a weld names the piece, not the PT NO.

| Field | Value |
|---|---|
| `id` | Any name unique in the transcript, such as `SP1-a`. |
| `pt_no` | The PT NO of the pipe. |
| `spool` | The SPOOL the piece belongs to. |
| `mark` | The cut pipe number printed on the drawing or in the cut length table (`<5>` → `"5"`). Leave it out when none is printed. |
| `length_mm` | The weld-end to weld-end length, as the MBOM cut length means it. Take the cut length table when the drawing has one. From centerline dimensions, subtract each fitting's take-off and add any field fit-up allowance. Leave it out when the drawing does not give it. |

The pieces of one PT NO should add up to its QTY in the material list. Say so in `notes` when they do not.

### Welds

| Field | Value |
|---|---|
| `no` | The balloon number as printed, such as `5`, `S-3`, or `S-7-1`. |
| `kind` | `shop` or `field`, by the drawing legend (for example circle shop, hexagon field) or by the SHOP/FLD column of a weld table on the FAB drawing. |
| `spool` | A shop weld: its SPOOL. A field weld: the SPOOL it joins to something off the drawing. Leave it out for a field weld between two SPOOLs of this drawing. |
| `members` | The two members the weld joins, each in one of the forms below. |

| Member form | Use for |
|---|---|
| `{"piece": "<piece id>"}` | Pipe. |
| `{"pt_no": "<PT NO>"}` | Any item that is not pipe: elbow, tee, olet, flange, nozzle, boss, lug. |
| `{"pt_no": "<PT NO>", "support_tag": "<support number>"}` | A part of a support, such as a lug. `pt_no` is the part PT NO after the slash of the support label, and `support_tag` is the support number printed with it. |
| `{"off_drawing": "<label>"}` | A member that is not on this drawing (`CONN TO`, `SEE ISO`). |

- Write a balloon that a DETAIL draws again only once.
- When one label carries several balloons for several lugs, write one entry per balloon with the same members.
- Never make up a weld that has no balloon on this drawing.

### Attachments

Only for drawings that weld attachments on with no balloon.

| Field | Value |
|---|---|
| `spool` | The SPOOL the attachment goes on. |
| `item` | `{"pt_no": ..., "support_tag": ...}` |
| `on` | Where it goes: a pipe piece or an item, in a member form. |
| `count` | How many go on that spot. |
| `welds_each` | Welds per attachment when a detail shows it. Otherwise leave it out. |
| `after_weld` | The balloon number just before the attachment when you walk the SPOOL from its lower-numbered end. |

### What the transcript leaves out

- MBOM part numbers. The API picks them from what each member is: its kind, NPS, support number, and pipe length.
- Weld types (BW, FIL ...). The API decides them from the two members.
- Joint numbers that are not printed. `N/A`, `T`, `EP`, and suffix letter rows are API rules.
- SPOOL drawings and their weld tables. They are made from the joint list, so reading them would copy the answer instead of building it.

## Procedure

1. Ask for the profile when the user has not named it. Ask whether the user has the MBOM of the drawing's SPOOLs.
2. Run the schema command and read `fab-transcript.schema.json` for the current field names.
3. Read the drawing and write the transcript. Record each uncertain reading in `notes`.
4. Build `mbom` from the MBOM rows of the drawing's SPOOLs, if the user has them.
5. Write `joint-request.json` and run the build command. Keep the request and `joint-result.json` in the same folder, and give both paths.
6. For a 422, fix the transcript as the problems say and send it again. Do not change what the drawing prints to make the API accept it. Ask the user when the drawing is unclear.
7. Answer in the format below.

## Answer format

Give `iso` and `profile`. Then one table per SPOOL, rows in the API's order:

| Joint No. | Part-1 | Part-2 | Weld Type | Status |
|---|---|---|---|---|
| `joint_no` | `part1` | `part2` | `weld_type` | `status` |

- `OK`: the API decided the row.
- `UNRESOLVED`: the API could not settle a part number, or no MBOM was sent. Under the table, give each such row's `basis`. It names the candidates the API found, or why it found none. Do not pick one.
- `weld_type` `-` belongs to `N/A` and `EP` rows. They are not welds.
- `source` names the rule that made the row: `balloon` (a weld balloon), `attachment`, `field` (an `EP` row), `no-bw` (an `N/A` row), or `mbom-thread` (a `T` row). Give `basis` when the user asks why a row has its part numbers or weld type.

Then list `skipped`: each `spool`, `weld_no`, and `reason`. These are balloons with no row, such as field welds, or welds to an item that the SPOOL MBOM does not hold. A long list of welds to items missing from the MBOM can mean that the MBOM rows belong to another SPOOL. Say so.

Say that the rows come from the transcript Claude made of the drawing. A balloon the transcript missed has no row. Ask the user to check the row count against the balloons on the drawing.

## Errors

| Response | What to tell the user |
|---|---|
| Connection fails | Check that you are on the company network and that the joint API server is running. |
| 422, `detail.message` with `detail.problems` | The transcript does not fit the form. Each problem names the field path, such as `items.0.section: Field required`, or a cross reference that points nowhere. Fix the transcript and send it again. |
| 422, `detail` is a string | The profile name is not one of the five. Ask the user for the profile. |
| 422, `detail` is a list | The body does not fit the request form, for example an `mbom` row with no `part_no` or `item`, or a `qty` that is not a number. Show `loc` and `msg`, fix the body, and send it again. |
