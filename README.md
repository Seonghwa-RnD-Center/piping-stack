# weld-stack

weld-stack is a Claude Code plugin with skills for ASME welding work. Each skill gets its numbers from a company API or from the code text, never from the model's memory.

## Skills

| Skill | What it does | Needs |
|---|---|---|
| `p-number` | Looks up the P-No. and Group No. of base metals in ASME BPVC Section IX Table QW/QB-422, for editions 2010 to 2025. Takes BOM MATERIAL strings such as `A234-WPB` or `SA182-F11 CL.2`. | The company P-No API |

To call the P-No API from your own code, see the client examples in Python, C#, Excel VBA, TypeScript, JavaScript, and PowerShell in [`skills/p-number/examples/`](skills/p-number/examples/README.md).

## Requirements

- [Claude Code](https://code.claude.com/docs).
- Read access to the private repository `Seonghwa-RnD-Center/weld-stack`. Claude Code clones it with your git credentials. If `git clone https://github.com/Seonghwa-RnD-Center/weld-stack.git` works in your terminal, the install works too. If it fails, run `gh auth login` and `gh auth setup-git`, or ask the organization for access.
- `curl` on your `PATH`.
- A connection to the company network. The `p-number` skill calls the P-No API at `http://2PMAI.seonghwa.co.kr:8010`.

## Install

The repository is its own marketplace. Add it, then install the plugin from it.

In a Claude Code session, run these commands:

```text
/plugin marketplace add Seonghwa-RnD-Center/weld-stack
/plugin install weld-stack@weld-stack
```

From a terminal, run these commands instead:

```bash
claude plugin marketplace add Seonghwa-RnD-Center/weld-stack
claude plugin install weld-stack@weld-stack
```

Restart Claude Code after the install. Run `/plugin` and check that `weld-stack` is listed as enabled.

To install for one project only, add `--scope project` to the install command. Claude Code then records the plugin in that project's `.claude/settings.json`, so everyone who opens the project gets it.

## Check the install

Ask Claude for a P-No.:

```text
What is the P-No. of SA182-F11 CL.2 in the 2021 edition?
```

Claude calls the P-No API and answers with a table like this one:

| MATERIAL | Status | P-No. | Group No. | Basis |
|---|---|---|---|---|
| SA182-F11 CL.2 | MATCH | 4 | 1 | A or SA-182 F11, Cl. 2 (line 51) |

The answer also names the edition and the data source tag, for example `bpvc-ix/2021`. You can give several materials at once, or paste a column of BOM MATERIAL values.

To check that the API is reachable from your PC, run this command:

```bash
curl -sS http://2PMAI.seonghwa.co.kr:8010/editions
```

## Update

Pull the latest version of the marketplace, then update the plugin:

```bash
claude plugin marketplace update weld-stack
claude plugin update weld-stack@weld-stack
```

Restart Claude Code to load the new version.

## Uninstall

```bash
claude plugin uninstall weld-stack@weld-stack
claude plugin marketplace remove weld-stack
```

## Configuration

| Variable | Default | Used by |
|---|---|---|
| `WELD_PNO_API_URL` | `http://2PMAI.seonghwa.co.kr:8010` | `p-number` |

Set the variable to use another P-No API server, such as one on your own PC. Put it in the `env` block of `~/.claude/settings.json`, so the commands that Claude runs can see it:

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
| `marketplace add` fails with an authentication or "not found" error | Git has no access to the private repository | Run `gh auth login` and `gh auth setup-git`, or ask for access to the organization |
| Claude says it cannot reach the P-No API | You are off the company network, or the server is down | Connect to the company network, then run the `curl` check above. If the check fails on the company network, tell the server owner |
| Claude answers without calling the API, or says it has no permission | The `p-number` skill or its `curl` call was not allowed | Allow the skill and the `curl` command when Claude Code asks. Do not use a P-No. that Claude gives without the API |
| The answer says an edition is not held | The API holds only the editions that `/editions` lists | Ask again with a listed edition |
| A material shows `AMBIGUOUS`, `NOT_FOUND`, or `UNPARSED` | The string matches several table rows, no row, or no known pattern | Check the material by hand against the table. Claude shows the candidate rows when there are any |

## Data and copyright

The P-No. data comes from ASME BPVC Section IX Table QW/QB-422. The ASME text is copyrighted. This plugin holds no table data. The company P-No API builds its data from the company's internal code repository, and each answer cites the edition, the source tag, and the table line.
