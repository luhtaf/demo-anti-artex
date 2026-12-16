# NemesIIS (CVE-2026-142748) — Safe Learning Lab

[![CI](https://github.com/zake1god/nemesiis-cve-2026-142748-lab/actions/workflows/ci.yml/badge.svg)](https://github.com/zake1god/nemesiis-cve-2026-142748-lab/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)
[![Lab: safe emulation](https://img.shields.io/badge/Lab-safe%20emulation-2ea44f.svg)](#what-this-lab-is-and-is-not)

NemesIIS is the name used for **CVE-2026-142748**, a critical remote code execution vulnerability in classic ASP.NET on Microsoft .NET Framework when hosted on IIS. A specially crafted, unauthenticated web request can cross a dangerous boundary: text from a URL path can influence source code that ASP.NET dynamically generates and compiles.

Microsoft released security updates on December 8, 2026. Public advisories report active exploitation. Internet-facing IIS servers running classic ASP.NET should be patched and restarted as a priority. ASP.NET Core is not affected by this CVE.

## What this lab is — and is not

This repository contains a **safe conceptual emulation**, not Microsoft's vulnerable code and not a weaponized exploit.

- It demonstrates how attacker-controlled path text can accidentally be treated as generated instructions.
- The only simulated “impact” is writing a harmless canary file inside an isolated container.
- It never starts a shell and cannot execute arbitrary commands.
- It binds only to `127.0.0.1` by default.
- It is not a scanner and must not be used to test public systems.
- It cannot determine whether a real IIS server is vulnerable. Use Microsoft's update guidance and authenticated asset inventory for that.

## Plain-English explanation

Imagine a receptionist copying a visitor's name onto an instruction sheet:

```text
VISITOR_NAME=Alice
DEFAULT_ACTION=NOOP
```

If the receptionist treats unusual line separators inside the name as new instructions, a visitor may be able to turn data into an instruction:

```text
VISITOR_NAME=Alice
LAB_ACTION:WRITE_CANARY
DEFAULT_ACTION=NOOP
```

That data-versus-code boundary is what the lab teaches. The real NemesIIS vulnerability occurs in the ASP.NET dynamic compilation pipeline and is much more serious: successful exploitation can execute code with the application pool's privileges.

## Lab architecture

```mermaid
flowchart LR
    A[Local browser or demo script] -->|crafted path| V[Vulnerable-mode container :8080]
    A -->|same path| F[Fixed-mode container :8081]
    V --> G[Toy source generator]
    G -->|interprets injected marker| C[Writes harmless canary in container tmpfs]
    F --> N[Canonicalize and reject control characters]
    N --> Z[No canary]
```

The two services use the same application with different modes so the behavior is easy to compare.

## Quick start

Requirements:

- Docker Engine or Docker Desktop with Compose
- Python 3.10+ for the optional demo script

```bash
git clone https://github.com/zake1god/nemesiis-cve-2026-142748-lab.git
cd nemesiis-cve-2026-142748-lab
docker compose up --build -d
python scripts/demo.py
```

Expected result:

```text
VULNERABLE MODE (127.0.0.1:8080)
  HTTP: 200
  simulated_action: WRITE_CANARY
  canary_exists: true

FIXED MODE (127.0.0.1:8081)
  HTTP: 400
  error: rejected_after_canonicalization
  canary_exists: false
```

You can also open:

- Vulnerable mode: <http://127.0.0.1:8080>
- Fixed mode: <http://127.0.0.1:8081>

If Docker is unavailable, install the development requirements and start each
mode in a separate terminal:

```bash
python -m venv .venv
source .venv/bin/activate        # Windows: .venv\Scripts\activate
python -m pip install -r requirements-dev.txt
python scripts/run_local.py --mode vulnerable --port 8080
# second terminal:
python scripts/run_local.py --mode fixed --port 8081
```

Then run `python scripts/demo.py` from a third terminal. The local runner also
binds only to `127.0.0.1` and is intended for learning, not production use.

Stop and remove the lab:

```bash
docker compose down
```

No host directory is mounted. The canary lives in container `tmpfs` and disappears with the container.

## Try the comparison manually

First send a normal path:

```bash
curl --path-as-is 'http://127.0.0.1:8080/demo/ordinary-page.aspx'
curl --path-as-is 'http://127.0.0.1:8081/demo/ordinary-page.aspx'
```

Then run the safe trigger included in the repository:

```bash
python scripts/demo.py
```

The trigger contains a Unicode line separator followed by a lab-only marker. It is intentionally useless against IIS and has no command-execution primitive.

## How the lab maps to the real issue

| Real-world concept | Safe lab equivalent |
|---|---|
| IIS and classic ASP.NET on affected .NET Framework builds | A small Flask teaching application |
| Dynamic source-code generation and compilation | A toy text generator and restricted marker interpreter |
| Specially crafted characters in a URL path | A Unicode line separator in a local request |
| Arbitrary code execution | Creation of one fixed canary file in container `tmpfs` |
| Microsoft security update | Fixed mode canonicalizes once and rejects dangerous separators |

The mapping is educational, not byte-for-byte. The lab does not reproduce Microsoft's implementation.

## Why the fixed mode works

Fixed mode follows three simple rules:

1. Decode and normalize input once, before making a security decision.
2. Reject characters that can change the structure of generated text.
3. Keep untrusted data separate from instructions.

Real systems should install Microsoft's applicable .NET Framework security update rather than treating application filtering as a replacement for patching.

## Detection and response notes

Defenders should prioritize patch verification and endpoint telemetry over unauthenticated internet scanning. Public guidance recommends looking for:

- unusual encoded quotation marks or Unicode line separators in URL paths;
- unexpectedly long or abnormal paths reaching classic ASP.NET handlers;
- new files, web shells, or unexpected child processes of `w3wp.exe`;
- evidence of compromise before rotating secrets and ASP.NET machine keys.

See [the defender checklist](docs/DEFENDER-CHECKLIST.md) for a practical sequence.

## Testing

The tests verify that normal paths are harmless, vulnerable mode creates only the fixed canary, and fixed mode rejects the same input.

```bash
python -m venv .venv
source .venv/bin/activate        # Windows: .venv\Scripts\activate
python -m pip install -r requirements-dev.txt
pytest -q
```

## Responsible use

Use this project only on your own machine. Do not adapt it into a scanner, do not point payloads at third-party systems, and do not deliberately expose an unpatched IIS host to the internet. If you discover a potentially vulnerable system, follow the owner's disclosure process and avoid executing code or accessing data.

## References

- Microsoft Security Update Guide: <https://msrc.microsoft.com/update-guide/vulnerability/CVE-2026-142748>
- watchTowr intelligence overview: <https://watchtowr.com/intelligence/nemesiis-microsoft-iis-remote-code-execution-cve-2026-142748/>
- CERT-EU Security Advisory 2026-024: <https://cert.europa.eu/publications/security-advisories/2026-024>
- Canadian Centre for Cyber Security Alert AL26-030: <https://www.cyber.gc.ca/en/alerts-advisories/al26-030-critical-vulnerability-impacting-microsoft-net-framework-aspnet-cve-2026-142748>
- Microsoft Azure WAF and upgrade guidance: <https://techcommunity.microsoft.com/blog/azurenetworksecurityblog/addressing-cve-2026-142748-upgrade-guidance-and-azure-waf-mitigations/4580359>
- MITRE CWE-94: <https://cwe.mitre.org/data/definitions/94.html>

Credits: Microsoft MSRC; watchTowr; Searchlight Cyber; CERT-EU; Canadian Centre for Cyber Security; and the researchers and defenders who coordinated disclosure and response.
