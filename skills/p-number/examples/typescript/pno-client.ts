// Look up QW/QB-422 P-No. and Group No. through the company P-No API.
// Usage: node pno-client.ts A106-B "SA182-F11 CL.2" --edition 2021
// Node.js 22.18 or later runs .ts files directly. With older Node, use npx tsx pno-client.ts.

export type Status = "MATCH" | "AMBIGUOUS" | "NOT_FOUND" | "UNPARSED" | "DIRECT";

export interface Candidate {
  edition: string;
  line: number;
  spec_raw: string;
  spec_key: string;
  grade_raw: string | null;
  uns: string | null;
  p_no: string | null;
  group_no: string | null;
  product_form: string | null;
  thickness: string | null;
}

export interface Part {
  text: string;
  spec_key: string | null;
  grade: string | null;
  status: Status;
  p_no: string | null;
  group_no: string | null;
  candidates: Candidate[];
}

export interface Result {
  material: string;
  edition: string;
  status: Status;
  p_no: string | null;
  group_no: string | null;
  parts: Part[];
}

export interface Answer {
  edition: string;
  source: { tag: string; commit_sha: string };
  results: Result[];
}

const BASE_URL = process.env.WELD_PNO_API_URL ?? "http://2PMAI.seonghwa.co.kr:8010";

/** POST /pno. Leave edition out to use the latest one. */
export async function lookup(materials: string[], edition?: string): Promise<Answer> {
  const response = await fetch(`${BASE_URL}/pno`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify(edition ? { materials, edition } : { materials }),
  });
  if (!response.ok) throw new Error(`P-No API ${response.status}: ${await response.text()}`);
  return (await response.json()) as Answer;
}

if (import.meta.url === `file://${process.argv[1]}`) {
  const args = process.argv.slice(2);
  const at = args.indexOf("--edition");
  const edition = at >= 0 ? args.splice(at, 2)[1] : undefined;
  const answer = await lookup(args, edition);
  console.log(`edition ${answer.edition} (${answer.source.tag} @ ${answer.source.commit_sha.slice(0, 7)})`);
  for (const r of answer.results) {
    console.log(`${r.material}\t${r.status}\tP-No. ${r.p_no ?? "-"}\tGroup No. ${r.group_no ?? "-"}`);
  }
}
