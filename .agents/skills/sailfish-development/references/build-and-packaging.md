# Build and Packaging

## Build

Follow the repository's `AGENTS.md`: only run a build if the user explicitly requests it.

- Use the Sailfish SDK and its configured build environment.
- Inspect the existing project build system before changing it.
- Preserve existing targets, macros and packaging conventions.
- Do not link against host Qt libraries.
- Check compiler and linker errors before changing source code.
- Confirm the output architecture matches the target.

## RPM

- Inspect the existing RPM spec and manifest.
- Verify package name, version, release and architecture.
- Declare runtime dependencies correctly.
- Include required QML, resource and data files.
- Check install paths and file permissions.
- Avoid bundling libraries already provided by the platform unless required.

## Release

- If the user explicitly requests a build, build a clean package.
- Verify package contents when a package is available.
- Check dependencies against the target Sailfish release.
- Review Harbour requirements when distributing through Harbour.
- Do not claim release readiness without testing the package.
