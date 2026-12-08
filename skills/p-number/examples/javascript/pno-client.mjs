// Look up QW/QB-422 P-No. and Group No. through the company P-No API.
// Usage: node pno-client.mjs A106-B "SA182-F11 CL.2" --edition 2021
// Needs Node.js 18 or later (built-in fetch). Also runs in a browser on the company network.

const BASE_URL = globalThis.process?.env.WELD_PNO_API_URL ?? "http://2PMAI.seonghwa.co.kr:8010";

/** POST /pno. Resolves to { edition, source, results }. Leave edition out to use the latest one. */
export async function lookup(materials, edition) {
  const response = await fetch(`${BASE_URL}/pno`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify(edition ? { materials, edition } : { materials }),
  });
  if (!response.ok) throw new Error(`P-No API ${response.status}: ${await response.text()}`);
  return response.json();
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
