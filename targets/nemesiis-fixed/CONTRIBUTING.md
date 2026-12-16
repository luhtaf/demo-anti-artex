# Contributing

Contributions that improve clarity, accessibility, tests, container hardening, translations, or defender guidance are welcome.

Keep the lab safe:

- retain loopback-only port bindings;
- retain the non-root user, dropped capabilities, read-only filesystem, and `tmpfs` canary;
- keep the interpreter limited to the single fixed canary action;
- do not add real exploit paths, scanners, shells, or arbitrary code execution;
- cite primary or authoritative sources for factual changes.

Before opening a pull request:

```bash
python -m pip install -r requirements-dev.txt
pytest -q
docker compose config
```
