"""Look up QW/QB-422 P-No. and Group No. through the company P-No API.

Usage:
    python pno_client.py A106-B "SA182-F11 CL.2" --edition 2021

Needs Python 3.9 or later and no other packages. Set WELD_PNO_API_URL to use another server.
"""

import argparse
import json
import os
import urllib.request

BASE_URL = os.environ.get("WELD_PNO_API_URL", "http://2PMAI.seonghwa.co.kr:8010")


def lookup(materials: list[str], edition: str | None = None) -> dict:
    """POST /pno. Returns {"edition", "source", "results"}. Leave edition out to use the latest one."""
    body = {"materials": materials}
    if edition:
        body["edition"] = edition
    request = urllib.request.Request(
        f"{BASE_URL}/pno",
        data=json.dumps(body).encode("utf-8"),
        headers={"Content-Type": "application/json"},
    )
    with urllib.request.urlopen(request, timeout=30) as response:
        return json.load(response)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("materials", nargs="+")
    parser.add_argument("--edition")
    args = parser.parse_args()

    answer = lookup(args.materials, args.edition)
    source = answer["source"]
    print(f"edition {answer['edition']} ({source['tag']} @ {source['commit_sha'][:7]})")
    for r in answer["results"]:
        print(f"{r['material']}\t{r['status']}\tP-No. {r['p_no'] or '-'}\tGroup No. {r['group_no'] or '-'}")


if __name__ == "__main__":
    main()
