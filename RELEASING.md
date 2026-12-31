# Releasing Portlight

Each successful build on `main` publishes a GitHub release with an aarch64 RPM and changelog. GitVersion calculates the app version from a reachable `vMAJOR.MINOR.PATCH` tag and subsequent squash commits. CI appends its run number to the RPM release field. The `v0.1.0` tag is the initial baseline.

Use Conventional Commit messages for squash commits on `main`. `fix:` increments the patch version, `feat:` the minor version, and `!` or a `BREAKING CHANGE:` footer the major version, including before 1.0. Other types preserve the app version. A later version tag can establish a new baseline. Push it before the relevant `main` build and use increasing versions.

Configure GitHub to allow squash merging only, using the PR title and description as the default squash message. Protect `main` by requiring a PR, the **Conventional PR title** check, a passing test job, and an up-to-date branch. Check the final squash commit message when merging. GitHub's commit metadata restriction is not available in this repository's ruleset.

The test workflow should run on `pull_request` events targeting `main`. Rerun a failed release workflow to retry publication.
