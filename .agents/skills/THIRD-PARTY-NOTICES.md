# Third-party notices for agent skills

Independently authored skills follow the repository's [MIT license](../../LICENSE) unless otherwise stated. Third-party notices below apply to the relevant material, not to all current or future skills.

## ilpianista/sailfishos-skills

- Source: [ilpianista/sailfishos-skills](https://github.com/ilpianista/sailfishos-skills)
- Upstream author: Andrea Scarpino (copyright 2026)
- License: MIT — [original license and copyright notice](licenses/ilpianista-sailfishos-skills.txt)
- Provenance: parts of the local Sailfish guidance were adapted from or informed by the upstream skill and subsequently revised for Portlight. The exact upstream revision and extent of reuse are not known.

| Local skill | Relationship to upstream |
| --- | --- |
| [sailfish-development](sailfish-development/SKILL.md), including its references | Partially derived from or informed by upstream `skills/sailfishos-app/`. Exact file-level mapping is unverified. |
| [sailfish-theming](sailfish-theming/SKILL.md) | Overlaps upstream `skills/sailfishos-app/references/guidelines.md` and official Sailfish guidance; direct derivation is unverified. |
| [qml](qml/SKILL.md) | No specific upstream derivation established. |
| [sailfish-picker-navigation](sailfish-picker-navigation/SKILL.md) | Portlight-specific navigation guidance; no specific upstream derivation established. |

The attribution is conservative: it preserves the upstream notice without asserting that all local skills were copied or adapted. The `.github/skills/` entries are forwarding wrappers, not separate upstream skills.

Other references consulted for the Sailfish development skill are documented in [source-notes.md](sailfish-development/references/source-notes.md).

## Adding skills or updating provenance

- Record the originating repository, source path, revision (if known), author, license, local skill path and whether the material is copied, adapted, or used only as a reference.
- Preserve applicable upstream copyright and license notices verbatim in `licenses/`; check file-level notices as well as repository licenses.
- Record meaningful adaptations and mark uncertain provenance as unverified. Do not infer direct copying from similar guidance alone.
- Check compatibility and permission before incorporating material under a different or unknown license.
- Keep this notice updated as skills are added or their sources are clarified.
