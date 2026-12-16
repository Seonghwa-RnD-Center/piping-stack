---
name: nde
description: Get the NDE (RT or UT, MT or PT, VT, HT, PMI, each as a %) and the PWHT verdict that each weld joint needs, with the code clause and edition behind each, through the company NDE API. Takes each line's applicable code with its edition, DESIGN PRESSURE, and DESIGN TEMPERATURE, and each joint's weld type, size, THK, and base metals. Judges ASME B31.1 and BPVC Section I, the company in-house rules, and a customer's rules when the user names the customer. Use when the user asks what NDE or PWHT a weld joint needs and why, or wants a drawing's NDE % and PWHT designations checked.
allowed-tools: Bash(curl:*)
---

# NDE and PWHT requirements

Take every NDE %, method, timing, PWHT verdict, and basis from the NDE API response. Never give one from memory, and never fill in a missing input with a guess.

## API

- Base URL: `${WELD_NDE_API_URL:-http://2PMAI.seonghwa.co.kr:8030}`. This is the company server, reachable only from the company network.
- To use a server you run yourself, set `WELD_NDE_API_URL=http://localhost:8030`.
- `POST /nde/requirements` takes a JSON body with `lines`, `joints`, and the optional `customer` and `pno_edition`. It returns one result per joint, in request order.
- `GET /rulesets` lists the editions the API holds (`codes.<code>.editions`), the in-house rules (`inhouse`), the customers that have a rule file (`customers[].name`), and the request fields each customer's rules read (`customers[].inputs`). The response is about 50 KB. Save it to a file and read only the part you need.
- `GET /health` returns `{"status": "ok"}`.

`lines` is an object. Each key is a line name that you choose, and each joint names its line in `line`. `joints` is an array, even for one joint.

```json
{
  "lines": {
    "L1": {"applicable_code": "ASME B31.1-2022", "design_pressure_bar": 50, "design_temp_c": 450, "medium": "Steam"},
    "L2": {"applicable_code": "ASME SEC. I (2023)", "design_pressure_bar": 120, "design_temp_c": 540, "medium": "Steam"}
  },
  "joints": [
    {"id": "J1", "line": "L1", "weld_type": "BW", "size": "6\"", "thickness_mm": 20, "spool": "S1",
     "members": [{"material": "A335-P11"}, {"material": "A234-WP11"}]},
    {"id": "J2", "line": "L1", "weld_type": "BW", "size": "6\"", "thickness_mm": 10, "spool": "S1",
     "members": [{"material": "A106-B"}, {"material": "A234-WPB"}]},
    {"id": "J3", "line": "L2", "weld_type": "O-LET", "size": "8\"", "branch_size": "2\"", "thickness_mm": 12,
     "members": [{"material": "A335-P22"}, {"material": "A182-F22", "p_no": "5A"}]},
    {"id": "J4", "line": "L1", "weld_type": "SW", "size": "1\"", "thickness_mm": 5,
     "members": [{"material": "A105", "name": "THERMOWELL"}, {"material": "A106-B"}]}
  ]
}
```

Write the body to a UTF-8 file named `nde-request.json`. Send it with `--data @nde-request.json`. Do not put the JSON on the command line. Shells on Windows can change quotes, the `"` in sizes, and Korean text.

```bash
curl -sS -m 120 "${WELD_NDE_API_URL:-http://2PMAI.seonghwa.co.kr:8030}/nde/requirements" \
  -H "Content-Type: application/json" --data @nde-request.json \
  -o nde-result.json -w "HTTP %{http_code}\n"
```

`-w` prints the HTTP status. For any status other than 200, `nde-result.json` holds the error `detail`.

```bash
curl -sS -m 60 "${WELD_NDE_API_URL:-http://2PMAI.seonghwa.co.kr:8030}/rulesets" -o nde-rulesets.json
```

### Top-level fields

| Field | Value |
|---|---|
| `customer` | The customer name. Send it only when the user names the customer. |
| `pno_edition` | The ASME Section IX edition year of Table QW/QB-422 for the P-No. lookup, as a string such as `"2021"`. A number is refused with 422. Send it only when the user names one. Without it, the P-No. API uses its latest edition. |

### Line fields

| Field | Value |
|---|---|
| `applicable_code` | The applicable code as the line list or the drawing writes it, with the edition year, such as `ASME B31.1-2022` or `ASME SEC. I (2023)`. The API judges B31.1 and Section I only. A line that names both is judged by Section I. |
| `edition` | The edition year, such as `2022`. Send it only when `applicable_code` has no year. |
| `design_pressure_bar` | DESIGN PRESSURE in bar(g). |
| `design_temp_c` | DESIGN TEMPERATURE in °C. |
| `medium`, `jurisdiction`, `system` | The medium, the code jurisdiction or PED category text, and the system code. Customer rules read them. |

### Joint fields

| Field | Value |
|---|---|
| `id` | The user's joint name. The API returns it unchanged. |
| `line` | The key of the joint's line in `lines`. |
| `weld_type` | `BW`, `O-LET`, `FIL`, `SW`, `GW`, `SEAL`, `TACK`, `HOLE`, `THRD`, or `N/A`. |
| `size` | One size as the whole string. Write NPS as `6"`, `1-1/2"`, or `2.5`, and OD in mm as `OD60.3` or `60.3MM`. The API cannot read `6" SCH80` or `6"x4"`. |
| `branch_size` | The branch size of an `O-LET`. Without it, the API judges by `size` and says so in `notes`. |
| `thickness_mm` | THK in mm, above 0. Every weld needs it. Only `HOLE`, `THRD`, and `N/A` rows may leave it out. |
| `members` | One or two base metals. Each has `material`, `p_no` when the user gives one, `group_no` when the user gives one, and `name`, the part name such as `THERMOWELL`, `VALVE`, or `STRAINER`. |
| `spool` | The SPOOL name. Joints with the same value are in one SPOOL. The in-house same-SPOOL PWHT rule reads it. |
| `remark` | The joint remark. `VALVE` or `SPECIAL ITEM` keeps the joint out of the same-SPOOL PWHT rule. |
| `pwht_applied` | `true` when the drawing designates PWHT for the joint. VOL and SURF then come back as examinations after PWHT. |
| `skid`, `spool_has_a106c`, `spool_has_a106b` | Whether the joint is a SKID joint, whether its SPOOL holds A106-C or A234-WPC, and whether its SPOOL holds A106-B. Customer rules read them. |

A field name that the API does not know, at the top level or inside a line, a joint, or a member, makes the API refuse the whole request with 422. Spell every field name as these tables do.

## Procedure

1. Collect the line inputs: the applicable code with its edition, DESIGN PRESSURE in bar(g), DESIGN TEMPERATURE in °C, and the medium. Add `jurisdiction` and `system` when the user has them.
2. Collect the joint inputs: weld type, size, branch size for an `O-LET`, THK in mm, and the material of each base metal. Add the P-No., part name, SPOOL, remark, and `pwht_applied` when the user gives them.
   - Never guess a missing input. Ask for it, or send the joint without it and report what the API says it lacks.
   - Do not run the `p-number` skill first. The API looks up each missing P-No. from the material name through the company P-No. API. Send `pno_edition` only when the user names the Section IX edition for that lookup.
   - Send a member's part name in `name`. The in-house THERMOWELL rule reads only `name`.
   - If the user gives a pipe schedule instead of a THK, ask for the THK in mm. Do not look it up from memory. You may convert inches at 25.4 mm per inch. Say that you converted.
3. Send `customer` only when the user names the customer. Run the `GET /rulesets` command and find the customer in `customers[]` by `name`. Its `inputs.line`, `inputs.joint`, and `inputs.member` name the request fields that its rules read. Collect each one that steps 1 and 2 did not, such as `system` or `medium`. A missing one can leave the customer layer `UNKNOWN`. If no entry has the name, or `customer.status` comes back `NOT_DEFINED`, tell the user the names in `customers[].name`.
4. Write `nde-request.json` and run the curl command. Keep the request and `nde-result.json` in the same folder, and give both paths.
5. Answer in the format below. If the user gave the drawing's NDE % or PWHT designation, also compare them as [Comparing with a drawing](#comparing-with-a-drawing) describes.

## Answer format

First give `customer.name` and `customer.status`, and `customer.note` when it is present. If `pno` is not null, give `pno.edition` and `pno.source.tag`, the QW/QB-422 edition used for P-No. lookup. `pno_edition` echoes the edition that the request asked for, or null. When `pno` is null, no lookup ran and no edition was used.

Then give one section per joint. Head it with `joint_no`, `id`, `weld_type`, and `status`. Under the heading, give `code.title` and `code.edition`, or `code.reason` when `code.status` is `UNKNOWN`. Give every `code.notes` entry, such as the nearest earlier edition that the API used.

| Material | P-No. | Source | Group No. |
|---|---|---|---|
| `material` | `p_no`, or "unknown" when null | `input`, or `pno-api` with `pno_status` | `group_no` |

A P-No. from `pno-api` came from the material name, not from the user. Say so once when any member has it.

Show one row for each entry of `requirements`.

| Item | Methods | % | Timing | Decided by | Basis |
|---|---|---|---|---|---|
| `item` | `methods` | `pct` | `timing` | `decided_by` | For each `basis` entry, `clause` and `edition`, then `text` |

- `VOL` is volumetric examination, `SURF` is surface examination, `VT` is visual examination, `HT` is hardness testing, and `PMI` is positive material identification.
- Any one method in `methods` meets the requirement. `["RT", "UT"]` means RT or UT. `["RT"]` means RT only.
- `AFTER_PWHT` means the examination is done after PWHT. `ANY` means before or after PWHT.
- The API judges three layers, `customer`, `inhouse`, and `code`. For each item, the highest layer that has a rule for the item decides it, in that order. `decided_by` names that layer.
- A code basis has `kind` `code`, a `clause` such as `Table 136.4.1-1`, and an `edition` tag such as `b31.1/2022`. Cite both. An in-house or customer basis has a null `edition`. Cite its `source` and `clause`.
- Quote `text` as the API gives it. Do not add a reason that the basis does not give.

`pct` is the share of the welds of this kind in the inspection lot that get a complete examination. A value under 100 is random examination as ASME B31.3 para. 344.1.3 (2020 edition) defines it. It is not a partial examination of each weld. The API does not judge B31.3. The clause only defines what a percentage means. Every code-layer requirement is 100%. A lower % comes from an in-house rule, such as PMI 10%, or from a customer rule that ranks above the code.

Give `pwht.status`, `pwht.reason`, each `pwht.basis` entry with its `clause` and `edition`, and `pwht.decided_by`.

| `pwht.status` | Meaning |
|---|---|
| `REQUIRED` | PWHT is required. One base metal that needs PWHT is enough, and so is the in-house same-SPOOL rule. |
| `NOT_REQUIRED` | No rule requires PWHT. |
| `PROHIBITED` | PWHT must not be done. The in-house THERMOWELL rule sets it on a weld with a `THERMOWELL` part when no code rule or material rule requires PWHT, because PWHT can damage the thread. |
| `UNKNOWN` | The API could not decide. `pwht.reason` says why, for example a member with no P-No., no code edition, a P-No. with no PWHT rule in that edition, or another weld in the same SPOOL whose PWHT is unknown. |
| `NOT_APPLICABLE` | The weld type is not judged for PWHT. This applies to `SEAL` and `TACK`. |

`pwht` is null for `INVALID` and `NOT_WELD` joints.

- `requirements[].overridden` lists a lower layer's requirement that asks for a higher % than the one applied. Each entry has `layer`, `methods`, `pct`, `timing`, and `basis`. Show each entry under the table with its basis, and say that a higher layer decided the item. For example, a customer RT 5% can replace a code RT or UT 100%, and the code 100% then shows here.
- `pwht.overridden` lists a base metal that the code says needs PWHT and that a higher layer exempts. Each entry has `layer`, `member`, and `basis`. Show each entry.
- Give every `notes` entry. Notes say how the table was read, which branch size was used, and which requirement was not applied.
- A `differs` value on a basis means that the API follows the company drawing-review tool there, and that the tool's criterion differs from the code text. The value starts with `HTML criterion`, where HTML is that tool, and ends in an anchor id after `#`, such as `b31-pwht`. The same marker can appear inside a `notes` entry. Give the anchor id. Say that `nde-api/docs/code-differences.md` in the company backend repository explains the difference. Do not explain the difference from memory.

| `status` | Meaning | What to show |
|---|---|---|
| `OK` | Every layer judged the joint. | The tables. |
| `UNKNOWN` | Part of the joint could not be judged. `requirements` and `pwht` hold only the part that was decided. | The tables, then every `reasons` entry. Say that the requirements are incomplete, and name the missing input. |
| `INVALID` | The joint does not fit the request form. `weld_type` and `code` show what the API could still read. `weld_type` is empty when it is not text, and `code` is null when the joint's line is not in `lines`. | `reasons`. Ask the user to correct the input. |
| `NOT_WELD` | `HOLE`, `THRD`, or `N/A`. | `notes`. The joint needs no examination and no PWHT. |

`layers` holds the separate verdict of each layer, `customer`, `inhouse`, and `code`. Each has `status`, `requirements`, `pwht`, and `reasons`. `layers` is null for `INVALID` and `NOT_WELD` joints. Show a layer when its `status` is `UNKNOWN`, or when the user asks what one layer requires.

| Layer `status` | Meaning |
|---|---|
| `OK` | The layer judged the joint. It can have no requirement. |
| `UNKNOWN` | The layer lacked an input. Its `reasons` names the input, for example `<customer>: missing input (system)`. |
| `NOT_SELECTED` | Customer layer only. The request has no `customer`. |
| `NOT_DEFINED` | Customer layer only. The customer has no rule file. |

The top-level `customer.status` is `DEFINED`, `NOT_SELECTED`, or `NOT_DEFINED`, with the same meanings.

### What the API does not judge

If the user's question depends on one of these, say that the API does not judge it and that a person checks the code text.

- Codes other than B31.1 and Section I. A B31.3 line comes back with `code.status` `UNKNOWN`.
- The conditional exemptions in the code text, such as PREHEAT or carbon content.
- The Group No. The API returns `group_no` but does not use it.
- The welding process, and full or partial penetration.
- Separate thickness definitions for examination and PWHT. The API reads one THK per joint.

## Comparing with a drawing

When the user gives the drawing's NDE % or PWHT designation for a joint, compare it with the final requirements. Ask for the drawing's % for each method, before PWHT and after PWHT separately when the drawing splits them, and for PWHT Y or N. Send `pwht_applied: true` for each joint that the drawing marks PWHT Y.

Take the designated % for each requirement this way:

- For `timing` `AFTER_PWHT`, the highest after-PWHT % among the methods in `methods`.
- For `timing` `ANY`, the highest % among the methods in `methods`, before or after PWHT.
- For `HT`, `VT`, and `PMI`, the drawing's % for that item.

A designated % at or above `pct` meets the requirement. Check each requirement, each method that the drawing designates, and the PWHT against the rows below. For PWHT, use the first row that fits.

| Case | Verdict |
|---|---|
| Designated % below the `pct` of a final requirement | Shortfall. Name `item`, `methods`, `pct`, `timing`, and `decided_by`. |
| Designated % below the `pct` of an `overridden` entry | Not a shortfall. Report it as a stricter requirement that the layer priority did not apply, with its `layer`. |
| The drawing designates a method that no final requirement and no layer requirement lists | Designation with no rule. Not a shortfall. |
| Designated % above the highest `pct` among the final and layer requirements that list the method | Over-designation. Not a shortfall. A drawing that keeps an overridden code 100% is not over-designated. |
| `pwht.status` `REQUIRED`, drawing N, and a `pwht.basis` entry with `clause` `same SPOOL PWHT` | Review item. The in-house rule carried PWHT over from another weld in the SPOOL. A person decides. |
| `pwht.status` `REQUIRED`, drawing N, and every `pwht.basis` entry has `kind` `code` and a null `differs` | Drawing fail. The code alone requires PWHT. |
| `pwht.status` `REQUIRED`, drawing N, any other basis | PWHT shortfall. Name `pwht.decided_by` and any `differs` anchor id. |
| `pwht.status` `PROHIBITED`, drawing Y | Prohibited designation. The in-house THERMOWELL rule forbids PWHT on this weld. |
| `pwht.status` `NOT_REQUIRED`, drawing Y | Over-designation. Not a shortfall. |
| `pwht.status` `UNKNOWN` or `NOT_APPLICABLE` | Not compared. Say why. |

- For an `UNKNOWN` joint, check shortfalls against the part that was decided, and skip the checks for designations with no rule and for over-designation. List `reasons`.
- Do not compare an `INVALID` or `NOT_WELD` joint.

## Errors

| Response | What to tell the user |
|---|---|
| Connection fails | Check that you are on the company network and that the NDE API server is running. |
| 422, `detail` is a list | The body does not fit the form. Each entry has `loc`, the path to the field, and `msg`. Examples are an empty `joints`, a field that the API does not know at any level (`type` `extra_forbidden`), and `true` or `false` in a line's number field. Show `loc` and `msg`, fix the body, and send it again. |
| 422, `detail` is a string | The company P-No. API refused the lookup, for example a `pno_edition` that it does not hold. Show `detail`. Ask the user for an edition that `detail` lists, or for the P-No. of every member. |
| 502 | The NDE API could not reach the company P-No. API, which it needs for members without `p_no`. Show `detail`. Ask the user to check the P-No. API server, or to give the P-No. of every member so that no lookup is needed. |
| 200 with an `INVALID` joint | Not an HTTP error. The API judged the other joints. Show the joint's `reasons`, which can be in Korean. |
