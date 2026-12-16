# CVE-2026-142748 (NemesIIS) proof of concept

This is a defenders only reproduction of CVE-2026-142748, nicknamed NemesIIS: an unauthenticated
remote code execution bug in classic ASP.NET on .NET Framework, running on Microsoft IIS. It is
built to test your own detection rules and patch status against a lab target, not to be pointed at
any host you do not own or have not been authorized to test.

## Affected product and versions

- Classic ASP.NET on .NET Framework 3.5, and 4.6.2 through 4.8.1, running on IIS with ASP.NET
  enabled. A stock IIS install with no custom application is enough; the bug is in the platform's
  runtime compiler, not in any one app.
- ASP.NET Core and .NET 5 or later are not affected.
- Microsoft shipped the fix on December 8, 2026, covering Windows Server 2016 through 2025 and
  Windows 10 and 11. No update was issued for Server 2008 R2, 2012, 2012 R2, or Windows 7, 8, 8.1,
  so those remain exploitable permanently.
- CISA added CVE-2026-142748 to its Known Exploited Vulnerabilities catalog on December 9, 2026.

## Root cause

ASP.NET's runtime page compiler embeds a page's physical file path, unescaped, inside a
`#ExternalSource("<path>", <line>)` directive when it generates source code for a compiled
.aspx page. The path comes from the request, so an attacker who can get illegal characters past
IIS's path checks can break out of that string literal and inject VB.NET source, which the
runtime compiler builds and runs with the IIS worker process's privileges, with one HTTP GET
request and no login. The real technique combines three tricks: Unicode curly quotes (U+201C and
U+201D) stand in for the blocked ASCII double quote to open and close the string literal, the
Unicode line separator (U+2028) stands in for a blocked newline between injected statements, and a
cookieless session URL token plus path padding gets the crafted path past length based path
checks. A full account is in the post this repo is linked from.

## What this repo contains

- `poc.py`: the proof of concept. One Python standard library script, no dependencies. It builds
  the crafted request path and sends a single GET request, then checks the response for a marker
  string and header that only appear if the target actually ran the injected code. The injected
  payload only writes that marker, nothing else; it does not read files, run commands, or persist.
- `run_poc.sh`: runs `poc.py` against a target URL given as `$1`.
- `lab_target/`: the target this was validated against. **This is not real Microsoft IIS.** Real
  IIS classic ASP.NET needs Windows and the .NET Framework runtime, which this box does not run.
  `lab_target/target.py` is a small, pure Python HTTP server that implements the same vulnerable
  data flow as the real bug: it takes the request path, looks for the same curly quote, line
  separator, and comment markers the real exploit uses, and if it finds a well formed injected
  block plus a reference to an existing page, it runs only two recognized statements,
  `Response.Write(...)` and `Response.AddHeader(...)`, and nothing else. It proves the exploit's
  request building logic reaches and triggers unescaped path content executing as code; it does
  not reproduce the real WinSxS traversal trick or the cookieless path and query length confusion
  IIS itself has, since those are specific to real Windows file layout and IIS's own request
  parser.
- `docker-compose.yml`, `Dockerfile.poc`, `lab_target/Dockerfile`: build both containers and run
  the target and the proof of concept on an internal Docker network with no internet egress and no
  published ports, so the test never touches anything outside the two containers.

## Build the lab target and run the proof of concept

```
cd CVE-2026-142748
docker compose up --abort-on-container-exit --exit-code-from poc-runner
docker compose down --rmi all
```

## Validation result

**validated**. Run against the lab target above, `poc.py` printed:

```
HTTP 200, X-NemesIIS: <nonce>
VALIDATED: NemesIIS marker and header observed, target executed injected code
```

This confirms the exploit's request construction (cookieless token, curly quote breakout, line
separator delimited statements, comment terminated injection, existing page check) reaches and
triggers code execution against the vulnerable data flow. It does not by itself confirm the exact
WinSxS traversal and cookieless path and query confusion steps used against real IIS, since those
depend on real Windows file layout this lab cannot reproduce; treat this as validating the
injection primitive, not a full end to end run against production IIS.

## Remediate

Install the December 8, 2026 .NET Framework cumulative update on every server that hosts ASP.NET
applications, then restart the server; update third party ASP.NET applications to a version that
bundles the fix. Check for the .NET Framework component packages themselves, not only the offering
KB, since some Windows versions expose the fix only through the component package. If a server
cannot be patched immediately, add this to its web.config as an interim mitigation:

```xml
<appSettings>
<add key="AppContext.SetSwitch:Switch.System.IO.UseLegacyPathHandling" value="false"/>
</appSettings>
```

or set a target framework of 4.6.2 or later in the app's configuration, which disables the legacy
path handling the traversal step depends on. Treat this as a stopgap, not a replacement for the
update: it blocks the traversal step this chain is believed to need, but it does not change the
underlying unescaped path to source code bug.

## Detect and monitor

Suricata, adapted from VulnCheck's published rules for this CVE:

```
alert http any any -> any any (
    msg:"CVE-2026-142748 NemesIIS ASP.NET code injection attempt";
    flow:to_server,established;
    http.uri.raw; content:"%E2%80%A"; nocase;
    pcre:"/^[^?]*(?:%E2%80%9[CD]|%EF%BC%82)[^?]*%E2%80%A[89]/i";
    reference:cve,CVE-2026-142748;
    classtype:web-application-attack;
    sid:9142748001; rev:1;
)

alert http any any -> any any (
    msg:"CVE-2026-142748 NemesIIS long path traversal attempt";
    flow:to_server,established;
    http.uri; content:"..";
    http.uri.raw; content:"/";
    pcre:"/^[^?]{150}/";
    pcre:"/^[^?]*(?:[\/\\]|%2f|%5c)(?:\.|%2e){2}(?:\.|%2e|%20)+(?:[\/\\]|%2f|%5c)/i";
    reference:cve,CVE-2026-142748;
    classtype:web-application-attack;
    sid:9142748002; rev:1;
)
```

Log query pattern (any log search tool that can regex a request path field), matching the same
indicators: a path containing a dot directory segment of three or more dots together with a
Unicode double quote (`%e2%80%9c`, `%e2%80%9d`, or `%ef%bc%82`), or a path containing the Unicode
line separator `%e2%80%a8` together with recognizable VB.NET source text such as
`Shared Sub New` or `#End ExternalSource`.

Host side indicator: each request that reaches the vulnerable compiler path starts the VB
compiler (`vbc.exe`) under the IIS worker process; a spike in `vbc.exe` child processes under
`w3wp.exe`, especially paired with a `whoami`, `hostname`, or `ipconfig` child process, is worth an
alert on its own.

## What mitigates it, and what does not

- The update stops it; it is the only fix for the underlying bug.
- Disabling legacy path handling (`UseLegacyPathHandling=false`, or `targetFramework` 4.6.2 or
  later) blocks the traversal step researchers believe this chain currently needs, but Microsoft
  and researchers describe it as an interim control, not a substitute for the patch; it does not
  change the unescaped path to source injection itself.
- A WAF rule that blocks the specific request shape (Suricata rules above, or Microsoft's
  published Azure WAF guidance) reduces exposure but is explicitly called supplementary by
  Microsoft, not a replacement for patching, since attackers can vary the padding, traversal
  depth, and target page and may find other request shapes that reach the same bug.
- Because the issue is in the ASP.NET runtime itself rather than in one application, patching one
  app on a server does not help; every ASP.NET application on an unpatched server shares the same
  exposure, including ones you did not write.

## Link back

Post: https://cyberautomations.com/blog/nemesiis-cve-2026-142748-lets-one-http-request-run-code-on-iis-poc-ins

This is a reproduction for defenders to test their own detection and patch status, built and run
only against a target in this repo on an isolated, egress free lab network. It is not a scanner
and does not target or discover any host other than the one you build from this repo.
