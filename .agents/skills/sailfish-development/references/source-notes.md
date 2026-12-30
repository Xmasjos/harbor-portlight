# Sources, provenance and further reading

This skillset is primarily adapted from [ilpianista/sailfishos-skills](https://github.com/ilpianista/sailfishos-skills) by Andrea Scarpino, with Portlight-specific changes and additional guidance informed by the references below. The upstream MIT license and copyright notice are preserved in [LICENSE](../../LICENSE).

## Primary official references

- Sailfish OS documentation: https://docs.sailfishos.org/
- Application development: https://docs.sailfishos.org/Develop/Apps/
- Qt reference: https://docs.sailfishos.org/Reference/Qt/
- Silica API reference: https://sailfishos.org/develop/docs/silica/
- Silica introduction: https://sailfishos.org/develop/docs/silica/sailfish-silica-introduction.html
- Packaging: https://docs.sailfishos.org/Develop/Apps/Packaging/
- General development overview: https://docs.sailfishos.org/Develop/

Official docs describe Silica as a QML module built on QtQuick, and describe
Sailfish applications as a combination of QML UI and optional C++ backend.
The Qt reference currently identifies Qt 5.6 as the Sailfish Qt line. Always
check release/kit-specific details.

## Community repositories reviewed

### abranson/build-sailfishos-skill

https://github.com/abranson/build-sailfishos-skill

- Repository describes a Codex skill for Sailfish RPM builds using Docker and
  `mb2`.
- Repository identifies its license as 0BSD.
- Used as a reference for the need to cover SDK/target discovery, builds,
  artifact handling and build diagnostics.
- No upstream skill or helper script is copied into this package.

### ilpianista/sailfishos-skills

https://github.com/ilpianista/sailfishos-skills

- Repository describes Agent Skills-compatible SailfishOS development skills
  for tools including Codex and Claude Code.
- Primary source of adapted SailfishOS skills, including their application-development guidance and portable, agent-neutral format.
- Copyright (c) 2026 Andrea Scarpino; MIT license. See the [upstream license](https://github.com/ilpianista/sailfishos-skills/blob/master/LICENSE).
- Adapted and supplemented for Portlight. The exact upstream revision used for the initial adaptation was not recorded.

### ozzi-/sailfish-os-emulator-skill

https://github.com/ozzi-/sailfish-os-emulator-skill

- Repository describes an emulator-oriented build/deploy/test harness.
- Its QML gotchas, testing, pipeline and harness documents are useful topics
  for independent investigation.
- No repository-level license was identified during preparation. Therefore
  no files, code, or distinctive text from this repository are redistributed
  here. Study ideas and verify technical claims independently before use.
- The emulator automation itself is intentionally out of scope.

### moWerk/sailfish-rag

https://github.com/moWerk/sailfish-rag

- Repository describes curated SailfishOS and mainline-porting knowledge as
  structured JSON for retrieval.
- Repository identifies its license as GPL-3.0.
- The structured dataset is not copied or redistributed in this package.
  Its separation of platform/application knowledge from unrelated mainline
  porting knowledge informed the decision to keep this skillset narrowly
  focused on app development.

## Other useful reference repositories

- Sailfish OS libsailfishapp: https://github.com/sailfishos/libsailfishapp
- Sailfish OS QML Live: https://github.com/sailfishos/qmllive
- OSM Scout project instructions: https://github.com/Karry/osmscout-sailfish
- Atlantic Browser: https://github.com/SpecSierra/atlantic-browser

Treat third-party application source as examples, not normative API documentation.
Check each project's own license before copying source code or substantial text.

## Provenance policy for future contributions

When adding material from another project:

1. Record the exact repository, path, revision/date and author where known.
2. Inspect the license at both repository and file level.
3. Do not copy from repositories with no applicable license without permission.
4. Preserve required notices for MIT/BSD/Apache and other licenses.
5. Keep GPL-derived material separate unless the resulting distribution is
   intentionally compatible with the applicable GPL obligations.
6. Distinguish verbatim excerpts, adaptations, factual notes and independently
   written guidance.
7. Recheck upstream links and release-specific technical claims periodically.
