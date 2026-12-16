# targets/

Sumber lab target yang dipakai skenario demo, sudah disertakan di repo supaya tidak bergantung pada clone lokal:

| Folder | Asal | Dipakai di |
|---|---|---|
| `php2shell-lab/` | `irraz/vulnerator-ai` → `labs/php2shell-lab` | Skenario 01, 02, 03 |
| `ArtexPot/` | `NebuSec/ArtexPot` (PolyForm Noncommercial 1.0.0, lihat `LICENSE`) | Skenario 04 |
| `nemesiis/` | `dexteon/CVE-2026-142748-poc` (lab emulasi NemesIIS) | Skenario 05 |
| `nemesiis-fixed/` | `zake1god/nemesiis-cve-2026-142748-lab` (MIT, lihat `LICENSE`) | Skenario 05 challenge remediasi |

Catatan:
- Semua target hanya untuk lab lokal terisolasi / edukasi.
- `ArtexPot/.env`, `php2shell-lab/Dockerfile.patched`, dan file runtime lain tidak di-commit (lihat `.gitignore`).
- Lab NemesIIS adalah emulasi Python, bukan IIS + .NET Framework Windows asli.
