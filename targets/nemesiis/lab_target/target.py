#!/usr/bin/env python3
"""
Lab target for CVE-2026-142748 ("NemesIIS") validation.

This is NOT real Microsoft IIS or ASP.NET. Real IIS classic ASP.NET cannot
be hosted on this box (Windows-only, .NET Framework runtime). This is a
small, self contained, pure Python stand in that implements the exact
vulnerable primitive the real bug relies on, so the proof of concept's
request-building logic can be validated end to end:

  1. ASP.NET's runtime page compiler embeds the page's file path, taken
     from the request, UNESCAPED into a #ExternalSource("<path>",1)
     source literal.
  2. The ASCII double quote is blocked by path checks, but the Unicode
     curly quotes U+201C/U+201D are legal in Windows paths and are also
     valid VB.NET string delimiters, so they are used to break out of
     that literal.
  3. The Unicode line separator U+2028 is used as a line break between
     injected statements.
  4. A trailing VB.NET comment (') swallows the rest of the real line.
  5. The request must still resolve to a real, existing .aspx file for
     the runtime compiler to actually be invoked.

This target parses an incoming request path for exactly that pattern and,
if well formed, "compiles and runs" only two recognized statement forms:
Response.Write(...) and Response.AddHeader(...). Nothing else is ever
executed; there is no eval, no shell, no file write.

Run with --network none is not usable since this needs to accept inbound
connections; run it on an internal, egress free Docker network instead
(see docker-compose.yml in this repo).
"""

import re
import urllib.parse
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

OPEN_Q = "“"
CLOSE_Q = "”"
LINE_SEP = " "
EXISTING_PAGE = "/target.aspx"

LINE_RE = re.compile(
    r'^Response\.Write\("(?P<write_val>[^"]*)"\)$'
    r'|^Response\.AddHeader\("X-NemesIIS","(?P<header_val>[^"]*)"\)$'
)


class VulnerableHandler(BaseHTTPRequestHandler):
    server_version = "LabIIS/1.0"

    def do_GET(self):
        raw_path = urllib.parse.unquote(self.path)

        token_idx = raw_path.find("/(X(A))/")
        if token_idx == -1:
            self._respond(400, "injection did not compile: no cookieless token")
            return

        tail = raw_path[token_idx + len("/(X(A))/"):]

        open_idx = tail.find(OPEN_Q)
        if open_idx == -1:
            self._respond(400, "injection did not compile: no open quote")
            return

        close_idx = tail.find(CLOSE_Q, open_idx + 1)
        if close_idx == -1:
            self._respond(400, "injection did not compile: no close quote")
            return

        after_close = tail[close_idx + 1:]
        comment_idx = after_close.find("'")
        if comment_idx == -1:
            self._respond(400, "injection did not compile: no terminating comment")
            return

        injected_block = after_close[:comment_idx]
        remainder = after_close[comment_idx + 1:]

        if EXISTING_PAGE not in remainder:
            self._respond(404, "page not found: target.aspx not resolved on this path")
            return

        lines = injected_block.split(LINE_SEP)
        write_val = None
        header_val = None
        for line in lines:
            line = line.strip()
            if not line:
                continue
            m = LINE_RE.match(line)
            if not m:
                continue
            if m.group("write_val") is not None:
                write_val = m.group("write_val")
            if m.group("header_val") is not None:
                header_val = m.group("header_val")

        body = write_val or ""
        self.send_response(200)
        if header_val is not None:
            self.send_header("X-NemesIIS", header_val)
        self.send_header("Content-Type", "text/html; charset=utf-8")
        self.send_header("Content-Length", str(len(body.encode("utf-8"))))
        self.end_headers()
        self.wfile.write(body.encode("utf-8"))

    def _respond(self, code, message):
        body = message.encode("utf-8")
        self.send_response(code)
        self.send_header("Content-Type", "text/plain; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, fmt, *args):
        pass


if __name__ == "__main__":
    server = ThreadingHTTPServer(("0.0.0.0", 8080), VulnerableHandler)
    server.serve_forever()
