#!/usr/bin/env bash
#
# update-youtube-cookie.sh — refresh the ytdl-cookies Secret from a browser export.
#
# Automates everything EXCEPT the browser login/export:
#   1. Normalize the export. The browser export omits the domain_flag column
#      (6 cols); yt-dlp / Python's http.cookiejar need 7. Inserts domain_flag=TRUE
#      for dot-domains.
#   2. Validate the jar parses and contains the auth cookies.
#   3. Apply it to the ytdl-cookies Secret (namespace: downloader).
#   4. Spin up a one-shot health-check pod to confirm yt-dlp authenticates.
#
# You still must log into YouTube in a browser and export cookies.txt (e.g. the
# "Get cookies.txt" Chrome/Firefox extension) when it expires. That step needs
# your Google login and can't be automated safely — don't store YouTube creds.
#
# Usage:
#   ./update-youtube-cookie.sh /path/to/exported-cookies.txt
#
set -euo pipefail

SECRET_NAME="ytdl-cookies"
SECRET_NS="downloader"
SECRET_KEY="cookies.txt"
HC_POD="cookie-health-check"

INPUT="${1:?Usage: $0 <exported-cookies.txt>}"
if [[ ! -f "$INPUT" ]]; then
  echo "ERROR: input file not found: $INPUT" >&2
  exit 2
fi

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
NORMALIZED="$TMP/cookies.txt"

echo "==> [1/4] Normalizing export (Safari table / Netscape -> 7-col Netscape)"
# Two input shapes are accepted:
#   * Netscape (e.g. "Get cookies.txt" extension):
#       domain  [domain_flag]  path  secure  expires  name  value
#     (some exports drop domain_flag -> 6 cols; it is inserted, all domains are .youtube.com)
#   * Safari "Copy" from Website Data (a table):
#       Name  Value  Domain  Path  Expires  Size  [secure]  [htponly]  [SameSite]
#     with a human-readable expiry ("2027-12-30, 2:33:21 PM" or "Session") and a
#     variable number of trailing flag columns. Both are normalized to 7-col Netscape.
python3 - "$INPUT" "$NORMALIZED" <<'PY'
import sys
from datetime import datetime

src, dst = sys.argv[1], sys.argv[2]
CHECK = "\u2713"  # ✓

def to_unix(s):
    s = s.strip()
    if s.lower() == "session":
        return "0"
    for fmt in ("%Y-%m-%d, %I:%M:%S %p", "%Y-%m-%d %I:%M:%S %p",
                "%Y-%m-%d, %H:%M:%S", "%Y-%m-%d %H:%M:%S"):
        try:
            return str(int(datetime.strptime(s, fmt).timestamp()))
        except ValueError:
            continue
    raise SystemExit(f"    FATAL: cannot parse expiry {s!r}")

def is_num(s):
    try:
        int(s); return True
    except ValueError:
        return False

out, n_safari, n_netscape, n_skip, saw_header = [], 0, 0, 0, False
with open(src, encoding="utf-8") as fh:
    for raw in fh:
        line = raw.rstrip("\n")
        if line.startswith("#") or line.strip() == "":
            if "Netscape" in line:
                saw_header = True
            out.append(line); n_skip += 1; continue          # Netscape header/comment
        f = line.split("\t")
        if f[0].strip().lower() == "name" and len(f) > 2 and f[2].strip().lower() == "domain":
            n_skip += 1; continue                            # Safari column header
        if f[0].startswith("."):                             # --- Netscape (domain first) ---
            if len(f) == 6 and is_num(f[3]):                 # 6-col: missing domain_flag
                out.append("\t".join([f[0], "TRUE", f[2], f[1], f[3], f[4], f[5]]))
            elif len(f) == 7 and is_num(f[4]):               # 7-col: already correct
                out.append("\t".join(f))
            else:
                raise SystemExit(f"    FATAL: unrecognized Netscape line: {line!r}")
            n_netscape += 1
        else:                                                # --- Safari table (name first) ---
            name, value, domain, path = f[0], f[1], f[2], f[3]
            secure = "TRUE" if len(f) > 6 and f[6] == CHECK else "FALSE"
            out.append("\t".join([domain, "TRUE", path, secure, to_unix(f[4]), name, value]))
            n_safari += 1

if not saw_header:
    out.insert(0, "# Netscape HTTP Cookie File")           # Safari tables have none
with open(dst, "w", encoding="utf-8") as o:
    o.write("\n".join(out) + "\n")
print(f"    detected: {n_safari} Safari-table + {n_netscape} Netscape lines "
      f"({n_skip} headers/comments skipped)")
PY

echo "==> [2/4] Validating jar + auth cookies + expiry"
python3 - "$NORMALIZED" <<'PY'
import sys, http.cookiejar, warnings, time
warnings.simplefilter("ignore")
jar = http.cookiejar.MozillaCookieJar(sys.argv[1])
jar.load(ignore_discard=True, ignore_expires=True)
keys = ["SID","SIDCC","SAPISID","HSID","SSID","LOGIN_INFO",
        "__Secure-PSID","__Secure-1PSID","__Secure-1PSIDCC"]
present = [c.name for c in jar if c.name in keys]
missing = [k for k in keys if k not in present]
print(f"    loaded {len(jar)} cookies; auth cookies present: {len(present)}/9")
if missing:
    print(f"    WARNING: auth cookies missing: {missing}")
now = int(time.time())
soon = []
for c in jar:
    if c.name in keys and c.expires and 0 < (c.expires - now)//86400 < 14:
        soon.append((c.name, (c.expires - now)//86400,
                     time.strftime('%Y-%m-%d', time.localtime(c.expires))))
if soon:
    print("    EXPIRY WARNING (soonest first):")
    for name, days, stamp in sorted(soon, key=lambda x: x[1]):
        print(f"      {name}: {stamp} ({days}d)")
else:
    print("    all auth cookies valid > 14 days")
if not present:
    print("    FATAL: no auth cookies parsed -> yt-dlp will run anonymous")
    sys.exit(3)
PY

echo "==> [3/4] Applying Secret ${SECRET_NS}/${SECRET_NAME}"
kubectl create secret generic "$SECRET_NAME" -n "$SECRET_NS" \
  --from-file="${SECRET_KEY}=${NORMALIZED}" \
  --dry-run=client -o yaml | kubectl apply -f -

echo "==> [4/4] Health-check: run yt-dlp with the new cookie"
kubectl delete pod -n "$SECRET_NS" "$HC_POD" --ignore-not-found >/dev/null 2>&1 || true
cat > "$TMP/hc-pod.yaml" <<'YAML'
apiVersion: v1
kind: Pod
metadata:
  name: cookie-health-check
  namespace: downloader
spec:
  serviceAccountName: ytdl-sub-serviceaccount
  restartPolicy: Never
  initContainers:
  - name: seed-cookies
    image: docker.io/busybox:stable
    command: ["sh","-c","cp /cookie-src/cookies.txt /cookies/cookies.txt && chmod 644 /cookies/cookies.txt"]
    volumeMounts:
    - name: cookie-src
      mountPath: /cookie-src/cookies.txt
      subPath: cookies.txt
      readOnly: true
    - name: cookies
      mountPath: /cookies
  containers:
  - name: health
    image: ghcr.io/jmbannon/ytdl-sub:latest@sha256:e921f41a64d43d0510f1f9734659d8c00310d174cef3795639c44b2aecd73862
    command: ["yt-dlp"]
    args:
    - --cookies
    - /cookies/cookies.txt
    - --no-warnings
    - --skip-download
    - --print
    - '%(title)s :: %(id)s'
    - 'https://www.youtube.com/watch?v=SYoL3t7C3B4'
    volumeMounts:
    - name: cookies
      mountPath: /cookies
  volumes:
  - name: cookie-src
    secret:
      secretName: ytdl-cookies
  - name: cookies
    emptyDir: {}
YAML
kubectl apply -f "$TMP/hc-pod.yaml" >/dev/null

for _ in $(seq 1 40); do
  PH=$(kubectl get pod -n "$SECRET_NS" "$HC_POD" -o jsonpath='{.status.phase}' 2>/dev/null || true)
  if [[ "$PH" == "Succeeded" || "$PH" == "Failed" ]]; then break; fi
  sleep 3
done
echo "    pod phase: ${PH}"
if [[ "$PH" != "Succeeded" ]]; then
  echo "    --- health-check logs ---" >&2
  kubectl logs -n "$SECRET_NS" "$HC_POD" >&2 || true
  echo "==> FAIL: yt-dlp did not authenticate with the new cookie" >&2
  exit 1
fi
echo "    PASS: yt-dlp authenticated with the updated cookie"
kubectl delete pod -n "$SECRET_NS" "$HC_POD" --ignore-not-found >/dev/null 2>&1 || true
echo "==> Done. Secret updated and verified."
