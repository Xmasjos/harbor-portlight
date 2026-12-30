---
name: sailfish-development
description: Use when developing or reviewing Sailfish OS applications, QML, Silica, and related components.
---


- For QML and Silica development, see the `qml` skill.
- For theming and styling, see the `sailfish-theming` skill.
- Follow Sailfish packaging and Harbour requirements.
- Follow the repository's `AGENTS.md`: do not run builds unless explicitly requested. Prefer targeted, non-build validation.
- Verify QML imports, types and APIs against the target SDK.
- Prefer Silica components over generic Qt Quick Controls.
- Apply SOLID proportionately: keep behavior with its owning component (SRP); use stable contracts for real variation (OCP); ensure interchangeable components honor them (LSP); keep contracts small and consumer-focused (ISP); have callers depend on contracts, not implementations (DIP). Select active implementations at the boundary; avoid needless abstractions.

# References

- Qt compatibility: `references/compatibility-qt56.md`
- Silica UI: `references/silica-ui.md`
- QML and C++: `references/qml-and-cpp.md`
- Build and packaging: `references/build-and-packaging.md`
- Validation: `references/validation-and-debugging.md`
- Provenance and upstream license: `references/source-notes.md`
