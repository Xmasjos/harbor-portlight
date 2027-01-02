# Repository instructions

- Question assumptions, verify claims, and prefer the smallest correct change and concise explanations.
- Apply DRY when behavior and responsibility match: search for existing code that does the same job and extend or share it instead of adding a parallel version. Similar code with a different use or reason to change should remain separate so each implementation can diverge as needed.
- For Portlight-specific terminology, read [GLOSSARY.md](GLOSSARY.md) when a task involves those concepts.
- Write feature specs and acceptance criteria in GitHub Issues. Link the issue from the implementing PR.
- Keep implementation details in code and tests. Add or update repository docs in the same PR when they help someone use, build, maintain, or repeatedly verify Portlight.
- When lasting concepts, architecture, or workflows change, update relevant harness docs (glossary, instructions, skills) if useful; skip implementation details.
- Do not run project builds by default; only build when the user explicitly requests it. Builds are slow and produce verbose output. Prefer targeted, non-build checks and report what was not built or tested.
- For Sailfish APIs, consult the [Sailfish app docs](https://docs.sailfishos.org/Develop/Apps/) and [Silica API docs](https://sailfishos.org/develop/docs/silica).
- Target Sailfish OS, Sailfish Silica, Qt 5.6.3.
- Use documentation matching the active Sailfish SDK.
