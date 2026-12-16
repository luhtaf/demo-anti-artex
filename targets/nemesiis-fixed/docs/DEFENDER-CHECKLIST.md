# Defender checklist

This checklist is intentionally operational and does not contain an exploit.

## 1. Inventory

- Identify Windows hosts running IIS.
- Identify classic ASP.NET applications and installed .NET Framework versions.
- Include third-party products that embed or depend on classic ASP.NET.
- Prioritize systems reachable from the internet or untrusted networks.
- Do not treat ASP.NET Core-only systems as affected by this CVE without separate evidence.

## 2. Patch and restart

- Use the Microsoft Security Update Guide to select the update for each Windows and .NET Framework combination.
- Install the applicable .NET Framework security update.
- Restart the server or affected application as Microsoft directs.
- Confirm the installed build is at or above the fixed build for that branch.
- Do not rely on a WAF rule as the permanent fix.

## 3. Investigate exposed systems

- Review IIS and WAF logs for unusual encoded characters and abnormal URL paths.
- Review EDR data for unexpected child processes of `w3wp.exe`.
- Look for new or modified web-accessible files, scheduled tasks, services, users, and persistence.
- Compare application binaries and configuration against known-good versions.
- Preserve relevant evidence before remediation when compromise is suspected.

Public path indicators are hunting leads, not proof by themselves. Expect false positives and variants.

## 4. Recover carefully

- Isolate compromised systems.
- Rebuild from trusted media when integrity cannot be established.
- Rotate ASP.NET machine keys, connection-string credentials, API keys, and other secrets readable by the application pool after investigation.
- In a web farm, coordinate key rotation across nodes.
- Validate that monitoring and backups are working before returning service to production.

## 5. Reduce future exposure

- Remove classic ASP.NET components where they are not required.
- Limit management interfaces and internal applications to trusted networks.
- Alert on abnormal `w3wp.exe` process trees and web-root changes.
- Maintain an inventory that maps internet-facing services to Windows and .NET patch levels.
