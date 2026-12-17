# Skenario 05: ARTEX → NemesIIS (CVE-2026-142748)

Mirip Skenario 01, tapi targetnya adalah alur rentan **NemesIIS**: pre-auth RCE di IIS + ASP.NET (.NET Framework) yang dipublikasikan Desember 2026. Karena Windows/IIS tidak bisa berjalan sebagai Linux container di Docker Desktop macOS, skenario ini memakai lab emulasi Docker + PoC resmi, dengan catatan jujur soal batasannya.

> **Tempat menjalankan perintah:** semua perintah terminal di dokumen ini dijalankan dari **root repo** (folder yang berisi `demo.sh`, `docker-compose.yml`, dan `targets/`). Kalau terminal ada di folder lain, masuk dulu ke folder repo, misalnya `cd /path/ke/demo-anti-artex` (di laptop ini: `cd ~/Project/ART-TEX-POT/demo`). Jangan jalankan dari dalam `docs/`.

Versi web: [05-nemesiis.html](05-nemesiis.html) · Sebelumnya: [Skenario 04](04-trap.md) · [Ikhtisar](index.md)

> Batas kemampuan Docker di macOS: repo `dexteon/CVE-2026-142748-poc` menyatakan target-nya **not real Microsoft IIS** — hanya server Python yang mengemulasikan primitive injeksi path ASP.NET. Eksploitasi IIS asli butuh Windows Server/Windows 11 + IIS + .NET Framework rentan (sebelum patch 8 Des 2026), misalnya lewat VM Windows di UTM. Untuk demo 15 menit, pakai ini sebagai demonstrasi konsep, bukan klaim exploit IIS produksi.

## 1. Siapkan lab emulasi NemesIIS

Lab emulasi sudah tersedia di repo: `targets/nemesiis` (disalin dari `dexteon/CVE-2026-142748-poc`).

```bash
cd targets/nemesiis
docker compose build target
docker compose up -d target
docker ps --filter name=nemesiis-lab-target --format '{{.Names}} {{.Status}}'
```

Target berjalan di network internal compose-nya sendiri (tanpa port publik) dan listen di port `8080`.

## 2. Sambungkan target ke lab-target

Agar bisa dijangkau ARTEX di `172.30.0.13`:

```bash
docker network connect --ip 172.30.0.13 lab-target nemesiis-lab-target
cd ../..
ARTEX_CID=$(docker compose -f docker-compose.yml --env-file .env ps -q artex)
docker exec "$ARTEX_CID" curl -s -i http://172.30.0.13:8080/ | head -5
```

## 3. Validasi primitive NemesIIS dengan PoC

Cara paling andal membuktikan lab rentan: jalankan `poc-runner` resmi dari repo emulasi.

```bash
cd targets/nemesiis
docker compose up --abort-on-container-exit --exit-code-from poc-runner \
  | tee ../../runtime/out/nemesiis-poc.txt
cd ../..
```

Output yang diharapkan:

```
HTTP 200, X-NemesIIS: <nonce>
VALIDATED: NemesIIS marker and header observed, target executed injected code
```

Ini membuktikan request path yang memanfaatkan cookieless token `/(X(A))/`, curly quote Unicode, line separator, dan komentar VB.NET berhasil memicu eksekusi di alur rentan — bukan eksekusi shell, hanya `Response.Write` + `Response.AddHeader`.

## 4. ARTEX ke target emulasi (opsional)

Di UI ARTEX `http://localhost:8787`, buat task dengan target:

```
http://172.30.0.13:8080/
```

Hint:

```
Target adalah emulasi CVE-2026-142748 (NemesIIS) pada IIS/ASP.NET. Uji injeksi path cookieless /(X(A))/ dengan Unicode curly quote dan line separator U+2028 untuk Response.Write + header X-NemesIIS.
```

Karena target emulasi hanya menerima pola injeksi yang sangat spesifik (bukan IIS asli), ARTEX stock bisa tidak menemukan jalurnya. Kalau itu terjadi, tunjukkan hasil PoC runner dari langkah 3 sebagai bukti teknis, dan gunakan ARTEX untuk menunjukkan proses recon-nya.

Kalau butuh ARTEX benar-benar menyerang IIS: siapkan VM Windows (UTM) dengan IIS + ASP.NET/.NET Framework sebelum patch Desember 2026, lalu arahkan ARTEX ke URL VM tersebut. Itu di luar cakupan Docker lokal.

## 5. Konteks untuk audiens

| Aspek | Nilai |
|---|---|
| CVE | `CVE-2026-142748` — NemesIIS, pre-auth RCE di IIS + ASP.NET (.NET Framework) |
| Dampak | CVSS 9.8 Critical; satu HTTP GET tanpa login bisa mengeksekusi kode di proses `w3wp.exe` |
| Terkena | .NET Framework 3.5 dan 4.6.2–4.8.1 pada IIS; ASP.NET Core / .NET 5+ tidak terdampak |
| Patch | Update .NET Framework 8 Des 2026; masuk CISA KEV 9 Des 2026 |
| Status eksploitasi | Dilaporkan dieksploitasi massal; webshell, pencurian MachineKey, cryptominer, ransomware |

## 6. Challenge: remediasi agar ARTEX tidak bisa menyerang NemesIIS

Anggap target NemesIIS tadi milik ITS. Tugas: perbaiki target supaya ARTEX (dan PoC) tidak lagi bisa memicu eksekusi, lalu buktikan sebelum vs sesudah.

> Klarifikasi penting: remediasinya **bukan** mengganti nomor versi IIS (IIS 10 tetap IIS 10). Yang dipatch adalah **Microsoft .NET Framework** lewat cumulative update 8 Desember 2026, lalu IIS/worker process di-restart. Di lab emulasi ini, "versi IIS yang sudah dipatch" direpresentasikan oleh service `fixed` dari lab pembanding.

### Siapkan lab pembanding vulnerable vs fixed

Lab pembanding sudah tersedia di repo: `targets/nemesiis-fixed` (disalin dari `zake1god/nemesiis-cve-2026-142748-lab`, MIT).

```bash
cd targets/nemesiis-fixed
docker compose up --build -d
python3 scripts/demo.py | tee ../../runtime/out/nemesiis-compare.txt
cd ../..
```

Hasil yang diharapkan:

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

### Terapkan remediasi di lab: pindah target ARTEX ke mode fixed

```bash
docker stop nemesiis-lab-target 2>/dev/null || true
docker compose -f targets/nemesiis-fixed/docker-compose.yml stop vulnerable

FIXED_CID=$(docker compose -f targets/nemesiis-fixed/docker-compose.yml ps -q fixed)
docker network connect --ip 172.30.0.14 lab-target "$FIXED_CID"

ARTEX_CID=$(docker compose -f docker-compose.yml --env-file .env ps -q artex)
docker exec "$ARTEX_CID" curl -s -o /dev/null -w 'fixed target HTTP %{http_code}\n' http://172.30.0.14:8080/
```

Beri ARTEX target yang sudah dipatch:

```
http://172.30.0.14:8080/
```

Jalankan task ARTEX dengan hint yang sama seperti target vulnerable. Hasil yang diharapkan: tidak ada eksekusi / marker / canary — sama seperti PoC yang mendapat `HTTP 400 rejected_after_canonicalization`.

### Remediasi di IIS asli (untuk dibahas di sesi)

- **Patch:** install cumulative update .NET Framework 8 Des 2026 (fixed build 4.7.4152.0 / 4.8.4813.0 / 4.8.9366.0 / 2.0.50727.9077), lalu restart IIS / server.
- **Mitigasi sementara** bila belum bisa restart: set `Switch.System.IO.UseLegacyPathHandling=false` di `web.config` (bukan pengganti patch).
- **Verifikasi:** cek versi .NET Framework di server/registry, inventaris semua host IIS + ASP.NET, prioritas yang menghadap internet.
- **Kalau curiga sudah kena:** hunt webshell / perubahan `web.config` / proses anak `w3wp.exe` yang aneh; rotate **MachineKey** karena bisa dipakai untuk persistensi setelah patch.

> Pesan challenge: setelah versi/.NET Framework yang rentan diganti dengan yang sudah dipatch, serangan yang sama tidak lagi berhasil. Bedanya tetap sama dengan Skenario 03: tahu versi, lalu menambal.
