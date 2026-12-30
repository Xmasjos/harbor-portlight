# Validation and Debugging

By default, use targeted checks without running a build; follow the repository's `AGENTS.md`.

## Non-build validation

- Check QML imports and module versions.
- Check that used properties, signals and methods exist in the target SDK.
- Check C++ APIs against Qt 5.6.3.
- Check resource paths and QML file references.

## Build validation (only when explicitly requested)

- Build using the Sailfish SDK.
- Resolve compiler, linker and packaging errors.
- Inspect generated RPM metadata and contents.

## Runtime validation

- Launch on an emulator or device when available.
- Check startup, navigation and page transitions.
- Check lists, dialogs, menus and input behavior.
- Inspect QML warnings and application logs.
- Test relevant orientation and screen-size behavior.

## QML Live

Use QML Live in Sailfish IDE for rapid QML iteration when useful.

It does not replace:
- A complete SDK build.
- C++ compilation.
- RPM packaging validation.
- Runtime testing on the target environment.

## Reporting

Distinguish between:
- Built successfully.
- Launched successfully.
- Manually tested.
- Not tested.

Never imply a test was performed when it was not.
