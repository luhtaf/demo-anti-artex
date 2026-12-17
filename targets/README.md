# targets/

Lab target sources used by the demo scenarios, committed here so the repo does not depend on local clones:

| Folder | Source | Used in |
|---|---|---|
| `artex-reference/` | Backup of ARTEX 0.3.15 source (Hinln/ARTEX, AGPL-3.0, see `LICENSE`) | Build image ARTEX for all scenarios |
| `php2shell-lab/` | `irraz/vulnerator-ai` → `labs/php2shell-lab` | Scenarios 01, 02, 03 |
| `ArtexPot/` | `NebuSec/ArtexPot` (PolyForm Noncommercial 1.0.0, see `LICENSE`) | Scenario 04 |
| `nemesiis/` | `dexteon/CVE-2026-142748-poc` (NemesIIS emulation lab) | Scenario 05 |
| `nemesiis-fixed/` | `zake1god/nemesiis-cve-2026-142748-lab` (MIT, see `LICENSE`) | Scenario 05 remediation challenge |

Notes:
- All targets are for isolated local labs / education only.
- `ArtexPot/.env`, `php2shell-lab/Dockerfile.patched`, and other runtime files are not committed (see `.gitignore`).
- The NemesIIS lab is a Python emulation, not real Windows IIS + .NET Framework.
