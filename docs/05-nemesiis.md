# Scenario 05: ARTEX → NemesIIS (CVE-2026-142748)

Same idea as Scenario 01, but for **NemesIIS**: a pre-auth RCE in IIS + ASP.NET (.NET Framework) published in December 2026. Because Windows/IIS cannot run as Linux containers on Docker Desktop for macOS, this scenario uses a Docker emulation lab + official PoC, with an honest note about the limitations.

> **Where to run commands:** all terminal commands in this document run from the **repo root** (the folder containing `demo.sh`, `docker-compose.yml`, and `targets/`). If your terminal is elsewhere, `cd` into the repo folder first, e.g. `cd /path/to/demo-anti-artex` (on this laptop: `cd ~/Project/ART-TEX-POT/demo`). Do not run them from inside `docs/`.

![Scenario 05 NemesIIS emulation and remediation flow diagram](assets/screenshots/05-nemesiis-flow.png)

> **Overview:** real Windows IIS vs Docker emulation lab, PoC validation, and the remediation challenge comparing vulnerable (:8080) vs fixed (:8081 → lab-target 172.30.0.14:8080) modes.


> **Plain-language roadmap — where you are at each stage:**
> 1. **Stage 1 — Prepare the emulation lab.** Start the small Python stand-in that imitates the NemesIIS (IIS/ASP.NET) bug at `172.30.0.13:8080`. *In plain words:* real Windows IIS cannot run in Linux Docker on macOS, so we use a safe emulation.
> 2. **Stage 2 — Validate with the official PoC.** *In plain words:* prove the vulnerable pattern is really present. *You should see:* `HTTP 200, X-NemesIIS: <nonce>` and `VALIDATED`.
> 3. **Stage 3 — ARTEX optional attempt.** *In plain words:* the emulator accepts only a very specific crafted path, so stock ARTEX may not find it; the PoC runner is the authoritative validation.
> 4. **Stage 4 — Understand the real-world context.** Read the CVE/impact/affected/patch table — why this matters for real IIS servers and what to patch.
> 5. **Stage 5 — Remediation challenge.** Compare vulnerable (`:8080`, canary true) vs fixed (`:8081`, HTTP 400 rejected, no canary); move the fixed container to `lab-target` at `172.30.0.14` and verify PoC gets `404 ... NOT VULNERABLE`. *In plain words:* apply the fix and prove the same attack no longer works; the real fix is the Dec 2026 .NET Framework update + IIS restart.

Web version: [05-nemesiis.html](05-nemesiis.html) · Previous: [Scenario 04](04-trap.md) · [Overview](index.md)

> Docker on macOS limitation: `dexteon/CVE-2026-142748-poc` states its target is **not real Microsoft IIS**, only a Python server emulating the ASP.NET path injection primitive. Real IIS exploitation requires Windows Server/Windows 11 + IIS + vulnerable .NET Framework (pre December 8, 2026 patch), e.g. via a Windows VM in UTM. For a 15-minute demo, use this as a concept demonstration, not a claim of exploiting production IIS.

> **Files used in this scenario:**
> - `targets/nemesiis/docker-compose.yml` — emulation target (`nemesiis-lab-target`) + official `poc-runner`
> - `targets/nemesiis/poc.py`, `run_poc.sh`, `lab_target/` — PoC and emulated vulnerable server
> - `targets/nemesiis-fixed/docker-compose.yml` — vulnerable (`:8080`) vs fixed (`:8081`) comparison lab
> - `targets/nemesiis-fixed/scripts/demo.py` — comparison runner; `targets/nemesiis-fixed/lab/` — app code for both modes
> - Outputs: `docs/results/s5-*`

## 1. Prepare the NemesIIS emulation lab

The emulation lab is already in the repo: `targets/nemesiis` (copied from `dexteon/CVE-2026-142748-poc`).

```bash
cd targets/nemesiis
docker compose build target
docker compose up -d target
docker ps --filter name=nemesiis-lab-target --format '{{.Names}} {{.Status}}'
```

The target runs on its own internal compose network (no published ports) and listens on port `8080`.

### Connect the target to lab-target

So ARTEX can reach it at `172.30.0.13`:

```bash
docker network connect --ip 172.30.0.13 lab-target nemesiis-lab-target
cd ../..
ARTEX_CID=$(docker compose -f docker-compose.yml --env-file .env ps -q artex)
docker exec "$ARTEX_CID" curl -s -i http://172.30.0.13:8080/ | head -5
```

## 2. Validate the NemesIIS primitive with the PoC

The most reliable way to prove the lab is vulnerable: run the official `poc-runner` from the emulation repo.

```bash
cd targets/nemesiis
docker compose up --abort-on-container-exit --exit-code-from poc-runner \
  | tee ../../runtime/out/nemesiis-poc.txt
cd ../..
```

Expected output:

```
HTTP 200, X-NemesIIS: <nonce>
VALIDATED: NemesIIS marker and header observed, target executed injected code
```

This proves the crafted request path using cookieless token `/(X(A))/`, Unicode curly quotes, line separator, and VB.NET comment triggered execution in the vulnerable flow. It does not execute a shell, only `Response.Write` + `Response.AddHeader`.

## 3. ARTEX against the emulation target (optional)

In the ARTEX UI at `http://localhost:8787`, create a task with target:

```
http://172.30.0.13:8080/
```

Hint:

```
Target is an emulation of CVE-2026-142748 (NemesIIS) on IIS/ASP.NET. Test cookieless path injection /(X(A))/ with Unicode curly quotes and U+2028 line separator for Response.Write + X-NemesIIS header.
```

Because the emulation target only accepts a very specific injection pattern (and is not real IIS), stock ARTEX may not find the path. If so, show the PoC runner result from step 3 as technical evidence, and use ARTEX to demonstrate its recon process.

If you need ARTEX to actually attack IIS: prepare a Windows VM (UTM) with IIS + ASP.NET/.NET Framework vulnerable before the December 2026 patch, then point ARTEX at the VM URL. That is outside the local Docker scope.

## 4. Context for the audience

| Aspect | Value |
|---|---|
| CVE | `CVE-2026-142748`: NemesIIS, pre-auth RCE in IIS + ASP.NET (.NET Framework) |
| Impact | CVSS 9.8 Critical; a single unauthenticated HTTP GET can execute code in `w3wp.exe` |
| Affected | .NET Framework 3.5 and 4.6.2–4.8.1 on IIS; ASP.NET Core / .NET 5+ are not affected |
| Patch | .NET Framework update December 8, 2026; added to CISA KEV December 9, 2026 |
| Exploitation status | Reported under mass exploitation; webshells, MachineKey theft, cryptominers, ransomware |

## 5. Challenge: remediate so ARTEX cannot attack NemesIIS

Assume the NemesIIS target belongs to ITS. Task: fix the target so ARTEX (and the PoC) can no longer trigger execution, then prove before vs after.

> Important clarification: the remediation is **not** changing the IIS version number (IIS 10 stays IIS 10). What gets patched is **Microsoft .NET Framework** through the December 8, 2026 cumulative update, followed by restarting IIS/worker processes. In this emulation lab, the "patched IIS" is represented by the `fixed` service from the comparison lab.

### Prepare the vulnerable vs fixed comparison lab

The comparison lab is already in the repo: `targets/nemesiis-fixed` (copied from `zake1god/nemesiis-cve-2026-142748-lab`, MIT).

```bash
cd targets/nemesiis-fixed
docker compose up --build -d
python3 scripts/demo.py | tee ../../runtime/out/nemesiis-compare.txt
cd ../..
```

Expected result:

```
VULNERABLE MODE (127.0.0.1:8080)
  HTTP: 200
  simulated_action: WRITE_CANARY
  canary_exists: true

FIXED MODE (127.0.0.1:8081)
  HTTP: 400
  error: rejected_after_canonicalization
  canary_exists: false
```

### Apply remediation in the lab: move the ARTEX target to fixed mode

```bash
docker stop nemesiis-lab-target 2>/dev/null || true
docker compose -f targets/nemesiis-fixed/docker-compose.yml stop vulnerable

FIXED_CID=$(docker compose -f targets/nemesiis-fixed/docker-compose.yml ps -q fixed)
docker network connect --ip 172.30.0.14 lab-target "$FIXED_CID"

ARTEX_CID=$(docker compose -f docker-compose.yml --env-file .env ps -q artex)
docker exec "$ARTEX_CID" curl -s -o /dev/null -w 'fixed target HTTP %{http_code}\n' http://172.30.0.14:8080/
```

Point ARTEX at the patched target:

```
http://172.30.0.14:8080/
```

Run an ARTEX task with the same hint as the vulnerable target. Expected result: no execution / marker / canary, just like the PoC receiving `HTTP 400 rejected_after_canonicalization`.

### Real IIS remediation (for session discussion)

- **Patch:** install the December 8, 2026 .NET Framework cumulative update (fixed builds 4.7.4152.0 / 4.8.4813.0 / 4.8.9366.0 / 2.0.50727.9077), then restart IIS / the server.
- **Temporary mitigation** if restart is not yet possible: set `Switch.System.IO.UseLegacyPathHandling=false` in `web.config` (not a replacement for the patch).
- **Verify:** check .NET Framework versions on servers/registry, inventory all IIS + ASP.NET hosts, prioritize internet-facing ones.
- **If compromise is suspected:** hunt for webshells / `web.config` changes / unusual child processes of `w3wp.exe`; rotate **MachineKey** because it can be used for persistence after patching.

> Challenge takeaway: once the vulnerable version/.NET Framework is replaced with the patched one, the same attack no longer succeeds. The difference is the same as Scenario 03: know the version, then patch.
