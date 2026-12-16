# piping-stack

piping-stack is a Claude Code plugin with skills for ASME welding and piping BOM work. Each skill gets its values from a company API or from the code text, never from the model's memory.

## Skills

| Skill         | What it does                                                                                                                                                                                                         | Needs                          |
| ------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------ |
| `p-number`    | Looks up the P-No. and Group No. of base metals in ASME BPVC Section IX Table QW/QB-422, for editions 2010 to 2025. Takes BOM MATERIAL strings such as `A234-WPB` or `SA182-F11 CL.2`.                               | The inhouse P-No API           |
| `bom-convert` | Converts customer BOM descriptions into the 9 fields ITEM, MATERIAL, SIZE1, SIZE2, THK1, THK2, CLASS, TYPE, and REMARK. Takes a BOM file or a list of descriptions.                                                  | The inhouse BOM conversion API |
| `wps-select`  | Picks the WPS No. for each weld joint from a project's WPS list (xlsx). Takes the two base metals of each joint with P-No., thickness, and material, and returns every WPS whose P-No. pair and thickness range fit. | The inhouse WPS API            |
| `nde`         | Gives the NDE % and PWHT verdict for each weld joint under ASME B31.1 or BPVC Section I, with the clause and edition. Takes the design conditions and each joint's weld type, size, THK, and materials.              | The inhouse NDE API            |
| `weld-joint`  | Builds the shop weld joint list of each SPOOL (Joint No., BOM Part-1, BOM Part-2, Weld Type) from a FAB ISO drawing. Claude transcribes the drawing, and the API picks the MBOM part numbers, weld types, and joint numbers. Takes the drawing, the project's list style, and the SPOOL MBOM rows when you have them. | The inhouse joint API          |

To call the P-No API from your own code, see the client examples in Python, C#, Excel VBA, TypeScript, JavaScript, and PowerShell in [`skills/p-number/examples/`](skills/p-number/examples/README.md).

## Requirements

- [Claude Code](https://code.claude.com/docs).
- Access to GitHub. Claude Code clones the public repository `Seonghwa-RnD-Center/piping-stack`.
- `curl` on your `PATH`.
- A connection to the company network. The `p-number` skill calls the P-No API at `http://2PMAI.seonghwa.co.kr:8010`. The `bom-convert` skill calls the BOM conversion API at `http://2PMAI.seonghwa.co.kr:8000`. The `wps-select` skill calls the WPS API at `http://2PMAI.seonghwa.co.kr:8020`. The `nde` skill calls the NDE API at `http://2PMAI.seonghwa.co.kr:8030`. The `weld-joint` skill calls the joint API at `http://2PMAI.seonghwa.co.kr:8040`.

## Install

The repository is its own marketplace.

From a terminal, run this command. It adds the marketplace and installs the plugin in one step:

```bash
claude plugin install piping-stack --marketplace Seonghwa-RnD-Center/piping-stack
```

If Claude Code reports that `--marketplace` is an unknown option, run `claude update` and try again.

In a Claude Code session, run these commands instead:

```text
/plugin marketplace add Seonghwa-RnD-Center/piping-stack
/plugin install piping-stack@piping-stack
/reload-plugins
```

`/reload-plugins` loads the plugin into the running session. After a terminal install, start a new session or run `/reload-plugins` in an open one.

To install for one project only, add `--scope project` to the install command. Claude Code then records the plugin in that project's `.claude/settings.json`, so everyone who opens the project gets it.

## Check the install

Run this command. It lists the plugin's skills, `bom-convert`, `nde`, `p-number`, `weld-joint`, and `wps-select`:

```bash
claude plugin details piping-stack@piping-stack
```

Ask Claude for a P-No.:

```text
What is the P-No. of SA182-F11 CL.2 in the 2021 edition?
```

Claude calls the P-No API and answers with a table like this one:

| MATERIAL | Status | P-No. | Group No. | Basis |
|---|---|---|---|---|
| SA182-F11 CL.2 | MATCH | 4 | 1 | A or SA-182 F11, Cl. 2 (line 51) |

The answer also names the edition and the data source tag, for example `bpvc-ix/2021`. You can give several materials at once, or paste a column of BOM MATERIAL values.

To check that the APIs are reachable from your PC, run these commands:

```bash
curl -sS http://2PMAI.seonghwa.co.kr:8010/editions
curl -sS http://2PMAI.seonghwa.co.kr:8000/health
curl -sS http://2PMAI.seonghwa.co.kr:8020/health
curl -sS http://2PMAI.seonghwa.co.kr:8030/health
curl -sS http://2PMAI.seonghwa.co.kr:8040/health
```

## Update

Pull the latest version of the marketplace, then update the plugin:

```bash
claude plugin marketplace update piping-stack
claude plugin update piping-stack@piping-stack
```

Then run `/reload-plugins` in an open session, or start a new session.

## Uninstall

```bash
claude plugin uninstall piping-stack@piping-stack
claude plugin marketplace remove piping-stack
```

## Configuration

| Variable | Default | Used by |
|---|---|---|
| `WELD_PNO_API_URL` | `http://2PMAI.seonghwa.co.kr:8010` | `p-number` |
| `WELD_BOM_API_URL` | `http://2PMAI.seonghwa.co.kr:8000` | `bom-convert` |
| `WELD_WPS_API_URL` | `http://2PMAI.seonghwa.co.kr:8020` | `wps-select` |
| `WELD_NDE_API_URL` | `http://2PMAI.seonghwa.co.kr:8030` | `nde` |
| `WELD_JOINT_API_URL` | `http://2PMAI.seonghwa.co.kr:8040` | `weld-joint` |

Set a variable to use another API server, such as one on your own PC. Put it in the `env` block of `~/.claude/settings.json`, so the commands that Claude runs can see it:

```json
{
  "env": {
    "WELD_PNO_API_URL": "http://localhost:8010"
  }
}
```

## Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| `marketplace add` fails with a "not found" or network error | Git cannot reach GitHub, or the repository name is mistyped | Check that `git clone https://github.com/Seonghwa-RnD-Center/piping-stack.git` works in your terminal |
| Claude says it cannot reach the P-No API | You are off the company network, or the server is down | Connect to the company network, then run the `curl` check above. If the check fails on the company network, tell the server owner |
| Claude answers without calling the API, or says it has no permission | The `p-number` skill or its `curl` call was not allowed | Allow the skill and the `curl` command when Claude Code asks. Do not use a P-No. that Claude gives without the API |
| Claude fills in BOM fields without calling the API | The `bom-convert` skill or its `curl` call was not allowed | Allow the skill and the `curl` command. Do not use BOM fields that Claude gives without the API |
| Many BOM rows show `FAIL` | The BOM conversion server reached its Claude usage limit | Read the row's `note` and try again later |
| The answer says an edition is not held | The API holds only the editions that `/editions` lists | Ask again with a listed edition |
| A material shows `AMBIGUOUS`, `NOT_FOUND`, or `UNPARSED` | The string matches several table rows, no row, or no known pattern | Check the material by hand against the table. Claude shows the candidate rows when there are any |
| Claude gives an NDE % or a PWHT verdict without calling the API | The `nde` skill or its `curl` call was not allowed | Allow the skill and the `curl` command. Do not use an NDE % or a PWHT verdict that Claude gives without the API |
| An NDE answer shows a joint as `UNKNOWN` | An input is missing, the line has no edition year, the code is not B31.1 or Section I, or a material has no P-No. | Read the joint's reasons in the answer. Add the missing input and ask again |
| Claude gives joint part numbers or weld types without calling the API | The `weld-joint` skill or its `curl` call was not allowed | Allow the skill and the `curl` command. Do not use part numbers or weld types that Claude gives without the API |
| Every joint row shows `UNRESOLVED` with no part numbers | The request had no MBOM | Give Claude the MBOM rows of the drawing's SPOOLs and ask again |
| A joint shows `NO_PNO_PAIR` or `THICKNESS_OUT_OF_RANGE` | No WPS in the list has that P-No. pair, or no WPS thickness range holds both base metals | Check the P-No. and thickness inputs. If they are right, the project needs another WPS. For a thick member, a person can check the PQR coupon thickness against QW-202.4(b) |

## Data and copyright

The P-No. data comes from ASME BPVC Section IX Table QW/QB-422. The ASME text is copyrighted. This plugin holds no table data. The company P-No API builds its data from the company's internal code repository, and each answer cites the edition, the source tag, and the table line.

The BOM conversion API reads the company mapping DB and never writes to it. This plugin holds no mapping data.

The WPS API reads the WPS list file that you send with each request and does not keep it. This plugin holds no WPS data.

The NDE API holds the ASME B31.1 and Section I criteria as clause numbers and values for each edition, not the code text. Each answer cites the clause and the edition tag. This plugin holds no NDE or PWHT rules.

The joint API reads the drawing transcript and the MBOM rows that you send with each request and does not keep them. This plugin holds no joint list rules and no project data.
