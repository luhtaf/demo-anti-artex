# targets/

Lab target sources used by the demo scenarios, committed here so the repo does not depend on local clones:

| Folder | Source / purpose | Used in |
|---|---|---|
| `artex-reference/` | Backup of ARTEX 0.3.15 source (Hinln/ARTEX, AGPL-3.0, see `LICENSE`) | Build image ARTEX for all scenarios |
| `php2shell-lab/` | `irraz/vulnerator-ai` → `labs/php2shell-lab` (vulnerable **lab1**: PHP 8.2.34, `vuln.php` LFI, `upload_progress` On) | Scenarios 01, 02 |
| `php2shell-lab-patched/` | Dedicated **lab3** target: `Dockerfile` PHP 8.2.35 + OS upgrade, `upload_progress` Off, no `vuln.php`, compose port 18082, IP `172.30.0.15` | Scenario 03 |
| `ArtexPot/` | `NebuSec/ArtexPot` (PolyForm Noncommercial 1.0.0, see `LICENSE`) | Scenario 04 |
| `nemesiis/` | `dexteon/CVE-2026-142748-poc` (NemesIIS emulation lab) | Scenario 05 |
| `nemesiis-fixed/` | `zake1god/nemesiis-cve-2026-142748-lab` (MIT, see `LICENSE`) | Scenario 05 remediation challenge |

Notes:
- All targets are for isolated local labs / education only.
- `ArtexPot/.env` and other runtime files are not committed (see `.gitignore`).
- Lab1 (`php2shell-lab`) and lab3 (`php2shell-lab-patched`) are separate folders/compose files so they can coexist and be reproduced without editing each other.
- The NemesIIS lab is a Python emulation, not real Windows IIS + .NET Framework.
