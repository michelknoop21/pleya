# Pleya Verify for agents

Imperative reference for driving Pleya Verify from an agent session. Read
`docs/architecture/pleya-verify.md` first if you need the "why"; this file is only the "how" and
the "don't".

## First command

Before running anything against a real target, check whether the target can actually run:

- **tvOS**: `scripts/tvos_sim.sh doctor` (or `doctor --json`). It reports whether `idb` is
  installed and whether it can inject HID input into the simulator. Without `idb`, tvOS input
  falls back to AppleScript, which requires an unlocked, awake screen and silently drops
  keystrokes if the screen is off. Do not run a tvOS scenario before this comes back clean.
  Pleya Verify itself requires `idb`: its script calls are time-bounded and never fall back to
  AppleScript. A temporarily wedged companion retries once, then fails the run explicitly.
  Run only one Verify scenario at a time against a given simulator UDID, including runs from
  other worktrees. Both runs install the same Verify bundle ID; another install can terminate
  the first app mid-scenario. A connection-refused result after that is not UI evidence.
- **macOS / iOS-simulator**: there is no separate readiness command. `dart run bin/verify.dart run
  <scenario.yaml>` builds and boots as part of the run; a missing toolchain or simulator surfaces
  as a `run`-time `ERROR`, not a silent skip.
  For iPad landscape, `configure_view` first accepts an already-landscape live viewport; otherwise
  the app asks iOS for the orientation over `POST /v1/window`, so nothing on the host takes the
  keyboard or a window. A platform acknowledgement without a landscape viewport never counts as
  PASS. iPadOS honors that request because the driver's isolated app copy sets
  `UIRequiresFullScreen`, so Verify does not measure Split View or Stage Manager windows.
- **iOS with more than one booted iPhone simulator**: set `PLEYA_VERIFY_IOS_UDID`. Without it the
  run stops before the build, reported as `FAILED` with a `failure_message` that lists the booted
  devices, instead of picking one.

Every external tool call a driver makes (`simctl`, `plutil`, `codesign`, the build) goes through
`runBounded` (`pleya_verify/runner/lib/src/driver/bounded_process.dart`): 3 minutes by default,
30 for a build, 5 for `simctl bootstatus`. A call that outlives its limit is killed with its child
processes and the run ends as `FAILED` with a `ProcessTimeoutException` naming the command in
`failure_message` (not `ERROR`: the engine reports every exception during a run as a scenario
failure). A run that shows no progress is therefore a defect to report, not something to wait out.

Everything below assumes the working directory is `pleya_verify/runner/` (every subcommand resolves
`../scenarios`, `../automation_ids.yaml`, and `../..` for the repo root relative to that directory),
and that the Flutter SDK pinned in `.fvmrc` is on `PATH` (see `docs/agents/dependencies.md`, for why
a different SDK silently breaks formatting/codegen expectations elsewhere in this repo).

## Running an existing scenario

```
cd pleya_verify/runner
dart run bin/verify.dart list scenarios --json   # what exists, and their paths
dart run bin/verify.dart validate ../scenarios/<name>.yaml --json   # cheap: no simulator, no driver
dart run bin/verify.dart run ../scenarios/<name>.yaml --json
```

`run --json` always emits one JSON envelope with `result` set to exactly one of `PASS`, `FAILED`, or
`ERROR`:

- `PASS` / `FAILED`: the scenario actually executed against a driver; `FAILED` means an assertion or
  a `wait_until` timed out. `bundle_dir` points at the evidence bundle
  (`.build/pleya-verify/<run-id>/`): `report.md`, `manifest.json`, `scenario.resolved.yaml`,
  `focus-trace.json`, `app.log`, `driver.log`, `fixture/requests.jsonl`, plus `screenshots/*.png`
  and `ui-tree/*.json` per `snapshot:` step. When a `wait_until` poll got no answer from the app
  within the client deadline, the bundle can also have `stall-diagnosis.txt` (process state and a
  stack sample of the app and of the Metal compiler service, `vm_stat` of the host, macOS and iOS simulator only) and the step in `manifest.json` carries
  `app_silence_ms`. That file is evidence about the app, never a verdict. Its absence proves
  nothing: there is none on tvOS, none when the diagnosis itself failed, and none for an app that
  stalled for less than the client deadline. When another step than `wait_until` runs into that
  deadline the run ends there, and the diagnosis is taken afterwards: its sample then shows an app
  that may well be answering again. Read
  `app_silence_ms` in the manifest, the `stall diagnosis:` lines in `driver.log` and the gaps
  between timestamps in `app.log` before concluding that an app did or did not freeze. The sample
  runs beside the steps that follow the wait and only the end of the run waits for it (up to about
  60 s), so those steps run against an app that is being sampled. The fixture server logs are
  collected after the diagnosis, so in a failed run they can hold up to about 60 s of later requests. Dart frames in the sample have
  no names (debug build); a thread held in a native call does show that call.
  On iOS, tvOS and macOS `app.log` itself has a line when the main isolate stood still for two
  seconds or more, in whichever step it happened: `[PleyaVerify] main isolate stood still for
  8555 ms: cpu 250 ms, page-ins 5000, context switches 1560, rss 628 -> 504 MB`. How to read it:
  - CPU time close to the gap means the app was computing. Little CPU means it waited or was not
    scheduled; the line cannot tell those apart, and the context switches do not either.
  - Many page-ins point at the disk. Few page-ins do not rule out memory pressure: a page that comes
    back out of compressed memory does not count as one. A resident size (`rss`) that dropped over
    the gap is a hint of it, not proof.
  - The counters cover the whole process and the line does not name a call.
  - The clock runs on while iOS has the app suspended or the device sleeps, so that reads as standing
    still too.
  - No line is no proof that nothing stood still: a gap that never ends, or that the app does not
    survive, leaves none, and neither do several gaps just under two seconds. The other way round, a
    silence in `app.log` without this line can be an app that ran and had nothing to log.
  Only Verify builds have this. An AOT build without `PLEYA_VERIFY` was checked for it (Android
  arm64: nothing of it left in the binary); an iOS release build was not looked at.
  A `wait_until` that failed also says what the app drew while the runner waited, at the end of its
  failure message and as `app_frames` (`start`, `end`) on the step in the manifest:
  `[app frames: built 812 -> 812, rasterized 806 -> 806, lifecycle resumed -> resumed,
  framesEnabled true -> true, hasScheduledFrame false -> true]`. Read it before calling a screen
  slow. `built` unchanged with `hasScheduledFrame true` means the app asked for a frame and got
  none (not Dart code of the app, but a native call can still hold the thread; the stack sample
  says where); `framesEnabled false` means the platform had the app in
  the background; `built` unchanged with no frame scheduled is an idle app, which is normal; a
  rising count means the app was drawing and the screen really was not ready. In the first two
  cases the runner also takes the stack sample described above. The values come from the `frames`
  field of `/v1/health`; a missing reading shows as `n/a`, and an app without the field leaves the
  message as it was, which says nothing either way.
  **Extra time when nothing is drawn.** On a simulator the raster thread can wait for the Metal
  compiler service while the app itself answers. A `wait_until` on `ios-sim` or `tvos-sim` that reaches
  its timeout like that
  gets extra time, at most 60 s for the whole scenario. All of this has to be true at that moment:
  the app answers within a second, frames are enabled, a frame is scheduled, and neither `built` nor `rasterized`
  moved for at least 3 s. A hanging main thread, a wrong screen while frames keep coming, no
  scheduled frame and frames that are switched off fail at the old timeout. Once the app draws
  again the wait only gets back the time that was lost. No scenario is repeated.
  A run that used extra time says so, also when it passed: `Read this first` at the top of
  `report.md`, `notices` and `render_stall` (`extra_ms`, `stalled_ms`, `recovered`) in
  `manifest.json`, a line in `driver.log`, and the summary of the GitHub job. A `PASS` with such a
  notice is no proof that the screen appears in time. The runner sees that nothing is drawn, not why:
  an app that stops its own drawing for a while gets the extra time too. When no sample shows the
  compiler service, the notices say so; treat that run as a possible fault of the app. Such a run also
  takes the stack sample, and its end waits for that.
  When the sample shows it, `stall-diagnosis.txt` starts with one line `conclusion: the raster
  thread waits for a render pipeline ...`. Without that line the sample does not show this case.
  **Warm-up.** After every `launch` and `restart` on `ios-sim` and `tvos-sim` the runner asks the app
  to draw one blur off screen (`POST /v1/warmup`) and waits for that and for one frame after it, at
  most 30 s per scenario. The time and the outcome are in `driver.log` and as `render_warmup` on the
  step, and in the notices when it took more than 5 s. It never decides a scenario.
  **Waiting for the start queue (`ios-sim`).** Before every launch the runner looks whether the simulator is
  still starting another app (`xpcproxy_sim UIKitApplication:...`, after a cold boot usually Spotlight). It
  starts one app at a time, so ours would wait behind it. The runner waits at most 5 minutes and then
  launches anyway, under the ordinary ceiling. `driver.log` has a line `launch queue: free`,
  `still_busy` or `unknown`; a wait is also in the notices. After a launch that was killed on its
  ceiling the same line says what was still in front.
  **`seed_profile`** has 30 s instead of 10 and is sent once, never again. A slow answer is in the
  notices, and `answer_ms` is on the step.
  **One build per CI job (`ios-sim`).** With `PLEYA_VERIFY_REUSE_BUILD=1` the iOS driver uses the app of an
  earlier run, only when that build was finished and is of the commit that is checked out; otherwise it
  builds. It does not see changes that were not committed, so leave the variable off while editing.
  Read the bundle before concluding anything; a `FAILED` result without opening `report.md` and the
  relevant screenshot is a guess, not a finding.
- `ERROR`: the scenario never ran (missing file, parse/validation error, no driver for that
  `target:`). Fix the scenario or the environment, not the assertion.

Big P scenarios (`ios.assistant.*`) need `PLEYA_ASSISTANT_ENABLED=true` in the environment of `run`:
the iOS simulator driver reads it and adds the matching `--dart-define` to its build
(`pleya_verify/runner/lib/src/driver/ios_simulator_driver.dart:141`). Without it the rollout gate
keeps Big P hidden and the scenario fails on a missing face button.

The MCP layer (`pleya_verify/mcp/`) exposes `list_scenarios` and `run_scenario` as tools over
stdio, for a session that wants structured results without spawning a subprocess directly. Both
wrap the identical CLI subcommands above; `run_scenario`'s response includes a `reproduce` field
with the exact CLI invocation, so a result can always be checked by hand. There is no
`validate`-equivalent tool yet: validate a scenario via the CLI directly.

## Writing a new scenario

One `.yaml` file per test case in `pleya_verify/scenarios/`. Shape:

```yaml
name: <matches the file stem>
target: macos | ios-sim | tvos-sim
setup:
  - reset_app
  - seed: <fixture catalog name>
  - launch
  - sign_in: {base_url: "{{fixture}}", username: verify-owner, password: verify-password, setup_code: "{{fixture_setup_code}}"}
  - seed_profile: {name: Kind}                            # optional: second profile on the same connection
steps:
  - wait_until: {id: <automation id>, timeout: 30000}
  - assert: {id: <automation id>, insideViewport: true, state: {<field>: <value>}}
  - assert: {id: <automation id>, present: false}         # the node is not in the tree; no predicate beside it
  - press: <up|down|left|right|select|menu|delete>       # tvOS only
  - snapshot: <name>                                      # writes screenshot + ui-tree
```

`setup:` and `steps:` accept disjoint verb lists on purpose (`pleya_verify/runner/lib/src/
scenario/model.dart`): `setup:` never presses a key and never asserts, `steps:` never seeds or signs
in. A verb in the wrong section is a `validate`-time error with file and line, not a silent no-op.

Every `id:` you reference must exist in `pleya_verify/automation_ids.yaml`
(`dart run bin/verify.dart validate` checks this without a simulator). If the id you need does not
exist yet, that is a real gap: register an `AutomationDeclaredNode` for it in the widget, do not
fall back to a label-based or geometry-only assertion to work around a missing id.

For a `state:` assertion, use the field the widget itself renders from (a `state:` callback
mirroring a real `bool`/`enum`), never a proxy that merely correlates with it. `assert:
{state: {collapsed: !isCollapsed}}` (asserting the boolean *without inverting the bug*) is exactly
the kind of false-PASS Fase 12 exists to catch; see
`pleya_verify/scenarios/tvos.nav.glass-selector.yaml` for an example that separately
asserts `state.active` (the open page) and `state.selector` (the capsule target). DEC-120 originally named `tvos.nav.focus-switches-destination` as the reference gate for
DEC-081; A-24c briefly made Select the switch, and DEC-194 (4 November 2026) made the
ring on a destination pill the page again. NAV-GLASS1 (28 October 2026) adds the
single Apple TV glass selector; `tvos.nav.glass-selector` covers it under the same
switch-on-focus contract.
`tvos.sidebar.collapse` went with the sidebar.

`present: false` is one snapshot of the tree: the runner looks once and does not wait
(`_idReady` in `pleya_verify/runner/lib/src/engine/run_scenario.dart`). Before the screen has
rendered, every id is absent, so the assert would pass on a blank frame. Put a positive anchor from
the same render directly before it (a `wait_until` or `assert` on a node that must be there), as
`pleya_verify/scenarios/tvos.search.profile-scope.yaml` does with `tv.search.pill` before asserting
that the Recent gezocht row is gone.

For geometry assertions (`insideViewport`, `notOverlapping`, `minimumTapTarget`, `below`/`above`/
`leftOf`/`rightOf`, `sameRow`/`sameColumn`), see `pleya_verify/geometry/SPEC.md` for the full
function/argument table before guessing a shape.

## On failure

1. Open `report.md` and the relevant `screenshots/*.png` in the bundle before touching code. A
   `FAILED` scenario is evidence of a real behavior gap until proven otherwise, not evidence of a
   bad assertion.
2. If the fix is in product code: fix it, then rerun the exact scenario to confirm `PASS`, then run
   the wider suite the change could plausibly affect. Do not loosen the assertion to make it pass.
3. If the scenario itself was wrong (references a state that no longer exists, asserts something
   the product never promised), fix the scenario and say so explicitly. This is rare; treat it as
   the last resort, not the first guess.
4. Never edit `.build/pleya-verify/` by hand. It is generated evidence; a hand-edited bundle proves
   nothing.

## Never do this

- **Never drive tvOS input through `/v1/input/*`.** The gated engine fork claims every remote press
  before UIKit's responder chain runs (see `docs/agents/ui-and-tv.md`, Known failure modes section); a press synthesized over the
  automation transport does not exercise that path and proves nothing about a real Siri Remote.
  `TvosSimulatorDriver` only ever sends input through `scripts/tvos_sim.sh` (idb HID); do not add a
  tvOS scenario step or a driver change that routes around that.
- **Never treat `GET /v1/screenshot` as a visual source of truth.** It is a Flutter
  `RepaintBoundary` capture, diagnostic only (it skips platform compositing, mpv layers, and system
  chrome). A real PASS screenshot always comes from the platform/simulator capture
  (`xcrun simctl io … screenshot` or the macOS equivalent).
- **Never invent a fixture behavior to make a scenario pass.** If a scenario needs a capability the
  fixture or the product does not have yet (see `tvos.library.filters`, deferred by
  [DEC-080](../DECISIONS.md#dec-080-tvoslibraryfilters-is-deferred-geblokkeerd-door-het-pleya-server-cataloguscontract-g13)),
  defer the scenario explicitly rather than building a workaround that technically goes green.
- **Never claim UI/focus work is verified without running the relevant scenario(s) and reading the
  bundle**, unless the environment provably cannot run the target (no simulator, no macOS runner).
  In that case, say exactly what evidence is missing rather than reporting the work as verified.
