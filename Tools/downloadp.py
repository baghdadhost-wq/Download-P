"""Control one Download P instance, or distribute batch URLs across opted-in devices."""
import argparse
import json
import os
import urllib.parse
import urllib.request
import uuid


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, *args):
        return None


def request(origin, token, path, method="GET", body=None):
    parts = urllib.parse.urlparse(origin)
    if not (parts.scheme == "https" or
            (parts.scheme == "http" and parts.hostname in ("localhost", "127.0.0.1"))):
        raise ValueError("Require HTTPS or HTTP loopback")
    headers = {"Authorization": "Bearer " + token, "Content-Type": "application/json"}
    payload = None if body is None else json.dumps(body).encode()
    req = urllib.request.Request(origin.rstrip("/") + path, data=payload, method=method, headers=headers)
    with urllib.request.build_opener(NoRedirect).open(req, timeout=20) as response:
        return json.load(response)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--origin", default="http://127.0.0.1:17851")
    parser.add_argument("--queue", default="Main")
    sub = parser.add_subparsers(dest="action", required=True)
    sub.add_parser("list")
    for action in ["pause", "resume"]:
        sub.add_parser(action).add_argument("id", type=uuid.UUID)
    sub.add_parser("add").add_argument("url", nargs="+")
    batch = sub.add_parser("distribute")
    batch.add_argument("config", help="JSON array with origin and token_env per device")
    batch.add_argument("urls", help="UTF-8 file, one URL per line")
    args = parser.parse_args()
    if args.action == "distribute":
        with open(args.config, encoding="utf8") as f:
            workers = [(peer["origin"], os.environ[peer["token_env"]]) for peer in json.load(f)]
        if not workers:
            parser.error("No workers configured")
        with open(args.urls, encoding="utf8") as f:
            urls = [line.strip() for line in f if line.strip()]
        for i, url in enumerate(urls):
            origin, token = workers[i % len(workers)]
            request(origin, token, "/jobs", "POST", {"url": url, "queue": args.queue})
            print(f"Accepted {i+1}/{len(urls)} on {origin}", flush=True)
        return
    token = os.environ["DOWNLOADP_TOKEN"]
    if args.action == "list":
        print(json.dumps(request(args.origin, token, "/jobs"), indent=2, ensure_ascii=False))
    elif args.action == "add":
        for url in args.url:
            request(args.origin, token, "/jobs", "POST", {"url": url, "queue": args.queue})
    else:
        request(args.origin, token, f"/jobs/{args.id}/{args.action}", "POST")


if __name__ == "__main__":
    main()
