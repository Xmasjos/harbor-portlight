---
name: sailfishos-development
description: Develop, modify, debug, review, build and package native Sailfish OS applications using Sailfish Silica, QML, C++ and the Sailfish SDK. Use for Sailfish/Silica application work and Qt 5.6 compatibility questions; do not use for platform porting or kernel/hardware bring-up.
---

# SailfishOS application development

Use this skill for general Sailfish OS application development. It covers UI,
QML/JavaScript, C++ integration, build configuration, RPM packaging, debugging
and release validation.

## First: establish the target

Before writing code, inspect the repository and establish as much as possible:

- Sailfish OS release(s) being targeted.
- SDK/kit name and target architecture (emulator vs device).
- Actual Qt version reported by the configured kit.
- Whether the project uses qmake or CMake.
- Existing app template, entry point, QML import versions and C++ registrations.
- Existing runtime dependencies and Harbour constraints.

Prefer evidence in this order:

1. The project's configured Sailfish SDK kit and target sysroot.
2. The target device/emulator's installed Qt and QML modules, if accessible.
3. Official documentation for the matching Sailfish release.
4. Official general Sailfish documentation.
5. Existing applications known to target the same release.
6. General Qt documentation, only after checking its version.

Do not infer that every Sailfish release has exactly the same Silica API. The
platform documentation identifies Qt 5.6 as the Sailfish Qt line; if the user's
target is Qt 5.6.3, use that as the conservative baseline and verify exact patch
and module availability in the installed kit.

## Working method

1. **Read before changing.** Inspect the app entry point, page stack, QML files,
   C++ classes, project file, RPM spec, desktop file and manifest (if present).
2. **Follow the project.** Preserve its established structure and build system.
   Do not replace a Sailfish template with a generic Qt Quick template.
3. **Design for Silica.** Use native Silica navigation, controls, theme metrics,
   gestures and application cover conventions.
4. **Stay within Qt 5.6.** Consult `references/compatibility-qt56.md` before
   using newer Qt/QML/JavaScript APIs.
5. **Separate responsibilities.** Keep presentation in QML; put substantial
   business logic, native integration and reusable non-UI logic in C++ where
   justified. Avoid gratuitous C++ wrappers.
6. **Validate runtime QML.** A successful C++ build does not prove that imported
   QML modules or component types exist on the device.
7. **Build and report.** Use the project's configured Sailfish SDK. State what
   was built, on which target, and what was not runtime-tested.

## UI and QML

Read `references/silica-ui.md` for Silica patterns and `references/qml-and-cpp.md`
for QML/C++ integration.

Key rules:

- Use `import Sailfish.Silica 1.0` for Silica UI.
- Use QtQuick primitives where appropriate, but use Silica components for
  platform-native controls and navigation.
- Do not assume Qt Quick Controls 1/2 components are available or compatible.
  In particular, do not import `QtQuick.Controls 2` as a shortcut to obtain
  controls that Silica already provides.
- Check every proposed Silica type/property/method against the target release.
- Prefer the existing project's page-stack and application-window pattern.
- Respect Silica theme metrics and scaling; avoid hard-coded screen dimensions.
- Handle empty, loading, error and populated states.
- Make touch targets, scrolling, pulley menus, dialogs and back navigation
  consistent with Sailfish interaction conventions.
- Do not create a QML object conditionally with an imperative `if` statement in
  an object declaration. Use `visible`, `Loader` or a `Component` as appropriate.
- Avoid JavaScript features newer than the target engine unless verified.

## C++ integration

- Follow the project's existing startup and QML engine/view setup.
- Prefer Qt 5.6-supported APIs and the Sailfish application library conventions.
- Register C++ QML types/singletons explicitly and keep registration names and
  import versions consistent with QML.
- Ensure QObject properties emit the correct change signals so QML bindings
  update.
- Use context properties only where the existing architecture calls for them;
  avoid turning the root context into an unstructured global service locator.
- Check object ownership and lifetime when exposing C++ objects to QML.
- Keep blocking I/O and long-running work off the UI thread.
- Check the target's available Qt modules and development packages before adding
  a module dependency.

## Build and packaging

Read `references/build-and-packaging.md`.

- Use the existing qmake/CMake project configuration.
- For qmake projects, inspect `CONFIG += sailfishapp`, `QT`, `PKGCONFIG`,
  `SOURCES`, `HEADERS`, `DISTFILES`, translation declarations and install rules.
- Keep the RPM spec's `Name` aligned with the package target convention.
- Distinguish build-time requirements (`BuildRequires`) from runtime
  requirements (`Requires`).
- Verify QML import providers and package dependencies in the target SDK.
- Test both fast development deployment and RPM installation when practical.
- Build for the correct architecture: emulator and device packages are not
  interchangeable.
- Do not invent `sfdk` or `mb2` command options. Inspect installed help and
  project scripts when uncertain.

## Debugging and validation

Read `references/validation-and-debugging.md`.

Investigate in layers:

1. Build/compiler errors.
2. QML import/type errors.
3. Startup/entry-point errors.
4. Runtime exceptions and binding loops.
5. Missing package dependencies or permissions.
6. UI layout, scaling, orientation and interaction.
7. Harbour/package metadata and policy.

A missing QML module or type may only fail at runtime. Where possible, inspect
the actual target's QML import paths and installed module files. Do not treat
desktop preview as a substitute for testing on the target Sailfish environment.

QML Live is an optional convenience for rapid QML iteration when supported by
the installed Sailfish IDE/target. It is not a build, runtime-compatibility or
release-validation substitute.

## Release discipline

Before declaring work complete:

- Build with the intended Sailfish SDK target and architecture.
- Confirm all QML imports and non-standard module dependencies.
- Check runtime dependencies and RPM metadata.
- Check application desktop entry, icons, translations and installed paths.
- Test startup and the main user flows on an emulator or device if available.
- Check Harbour requirements for the intended release and distribution channel.
- Clearly separate verified results from assumptions and untested items.

## References

- [Qt 5.6 compatibility](references/compatibility-qt56.md)
- [Silica UI conventions](references/silica-ui.md)
- [QML and C++ integration](references/qml-and-cpp.md)
- [Build and packaging](references/build-and-packaging.md)
- [Validation and debugging](references/validation-and-debugging.md)
- [Sources and provenance](references/source-notes.md)
