# QML and C++

## QML

- Use the QML modules available in the target SDK.
- Keep presentation and simple UI state in QML.
- Extract complex logic into C++ when appropriate.
- Use explicit property types where supported.
- Avoid unnecessary bindings and deeply nested components.
- Keep signal handlers short.
- Avoid relying on undocumented component behavior.
- Use `Connections` or signal handlers for event-driven communication.
- Use `Loader` for genuinely conditional/lazy component creation.
- Avoid expensive JavaScript loops and synchronous file/network operations on the UI thread.
- Handle null, empty and error states explicitly.

## C++

- Follow the project's existing C++ standard and conventions.
- Use Qt APIs available in Qt 5.6.3.
- Prefer Qt containers and ownership conventions already used by the project.
- Parent QObject instances appropriately.
- Avoid dangling pointers and unmanaged QObject lifetimes.
- Use signals and slots for QML/C++ communication.
- Expose only the C++ API required by QML.

## QML integration

- Register custom types using Qt 5.6-compatible APIs.
- Verify QML module registration and import paths.
- Keep QML-facing properties and signals stable.
- Check object ownership when returning QObject pointers to QML.
- Avoid exposing implementation details unnecessarily.

## Debugging

- Check QML import errors first.
- Check property and signal names for spelling and type mismatches.
- Inspect runtime warnings.
- Verify registered types and module versions.