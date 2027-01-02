# MJUX

MJUX provides the shared Flutter app, record workspace and controls used by
Dataset. Import [package:mjux/mjux.dart](../lib/mjux.dart). Use JCore for
application state, record drafts and data access.

See [discussions and decisions](discussions.md) for design choices and open questions.

| Directory | Responsibility |
| --- | --- |
| [app](../lib/src/app/) | Sign-in, channel selection and the signed-in window |
| [workspace](../lib/src/workspace/) | Navigation, host actions, dock preferences and geometry |
| [panel](../lib/src/panel/) | One active Collection, Inspection or Form with a title and a toolbar |
| [control](../lib/src/control/) | Selectors, related labels, password dialog and auxiliary data display |
| [renderer](../lib/src/renderer/) | Typed StateRouter observers and renderer selection |

Start with the [API](api/README.md), [architecture](architecture/README.md)
and [renderer guide](staterouter-usage-guide.md). See the [feature record](feature/README.md)
and [development plan](plan/README.md) for coverage and future work.

## Local checks

Place the JCore checkout next to MJUX. Run `flutter pub get`, `flutter analyze`
and `flutter test` at the package root. The only example is
[Hello World](../example/lib/main.dart). Run `flutter test` and
`flutter run -d macos` from [example/](../example/) to try it.
It renders a single MJUX panel without a server or database.
