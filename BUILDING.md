# Building Portlight

Install Sailfish SDK, then initialize the Markdown parser from the repository root:

```sh
git submodule update --init --recursive
```

Open `harbour-portlight/harbour-portlight.pro` in Sailfish IDE and select a target kit. For Portlight Dev, which can be installed alongside Portlight, open `harbour-portlight/harbour-portlight-dev.pro` and select `rpm/dev/harbour-portlight-dev.spec` under **Projects → Build → Sailfish SDK Settings → Details** for each build configuration. Select **Deploy as RPM Package** in the run settings.

## Local version

About Portlight shows the version passed as the qmake argument `PORTLIGHT_BUILD_VERSION`, or the environment variable of the same name. To set it in Sailfish IDE, add an argument such as `PORTLIGHT_BUILD_VERSION=0.2.1-dev` to the build configuration. Use letters, digits, periods, underscores, plus signs and hyphens.

If no version is supplied, qmake uses GitVersion 6.8.2 when it is available in the SDK build environment and can access the Git checkout and tags. Otherwise, About shows `local`. Run qmake again and rebuild after changing the version or commits.

The local RPM version comes from the SDK and RPM spec. CI sets the displayed version to match its RPM. See [RELEASING.md](RELEASING.md) for the release workflow.
