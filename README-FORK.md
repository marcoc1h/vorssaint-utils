# About this fork

This is an unofficial personal fork of [Vorssaint](https://github.com/vorssaint/vorssaint-utils).
All credit for the app goes to the Vorssaint project and its contributors. It is not endorsed by
Vorssaint or by Promethee.

## Why it exists

The fork will add a **Promethee** module to the Dynamic Island, to replace the floating timer pill of
[Promethee](https://promethee.io), a gamified focus app for Mac.

Planned for V1 (nothing is implemented yet):

- live session time and the Promethee logo in the closed island;
- pause and resume from the open island;
- a task list that can be ticked off from the open island.

Pomodoro support is planned for V2. The feasibility study and the plan are in
[docs/promethee-spike.md](docs/promethee-spike.md) (in French).

## Working on it

- `upstream` is `vorssaint/vorssaint-utils`; `origin` is this fork.
- Work happens on `feature/promethee-island`.
- Build with `./build.sh --dev`, then run `./build/VorssaintDeveloper --selftest` and
  `./build.sh --test`. See [CONTRIBUTING.md](CONTRIBUTING.md).

## License and branding

The code stays under GPL-3.0-or-later; see [LICENSE](LICENSE). The license does not cover the Vorssaint
name, logo or identity: [TRADEMARKS.md](TRADEMARKS.md) requires any redistributed build to use its own
name, icon, bundle identifier, signing identity and update feed. This fork has not been rebranded, so
its builds are for local use only.
