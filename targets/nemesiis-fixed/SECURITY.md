# Security policy

## Scope of this repository

This project is a safe conceptual emulator. It contains no Microsoft code, no IIS exploit, no arbitrary command primitive, and no internet scanner.

Please do not submit requests that add:

- a working exploit for CVE-2026-142748;
- commands that target public hosts;
- automatic discovery or mass-scanning features;
- shell execution or a general-purpose code execution path to the lab;
- instructions for deliberately exposing an unpatched IIS server.

## Reporting a problem in the lab

If the lab unexpectedly allows arbitrary command execution, binds to a non-loopback host by default, or writes outside its configured canary directory, report it privately through GitHub's security advisory feature. Do not open a public issue containing a weaponized payload.

## Real-world vulnerability reports

For a suspected vulnerability in Microsoft products, follow Microsoft's coordinated vulnerability disclosure process. For a third-party system, use the asset owner's published security contact or bug-bounty program. Do not access data or execute code to prove impact.
