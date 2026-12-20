# Accessibility

PCalc Express provides explicit semantics for the expression editor, formatted
results, copy controls, calculator keys, application actions, window controls,
and the multiline resize handle. Symbol keys use spoken operation names such as
“Divide”, “Multiply”, and “Decimal point”. Result nodes expose both their unit
and current value.

Widget-level coverage lives in `test/accessibility_test.dart`. Run it with:

```sh
flutter test test/accessibility_test.dart
```

## Linux and AT-SPI

Linux accessibility must be tested through AT-SPI, not inferred from Flutter
widget semantics. Build a Linux debug bundle, then test either runner:

```sh
export AT_SPI_VALIDATOR="$HOME/bin/validate_atspi_export.py"
tools/test_linux_accessibility.sh build/linux-gtk4/x64/debug/bundle/pcalc_express
tools/test_linux_accessibility.sh build/linux/x64/debug/bundle/pcalc_express
```

The test detects GTK3 or GTK4, enables the appropriate accessibility bridge,
verifies a non-trivial tree, and requires named expression, calculation, and
result nodes. `GTK_A11Y=always` is not a valid GTK4 backend value.

## GTK4 engine finding

### App regression and limits of earlier checks

The initial app labels replaced button and selectable-result descendants using
`excludeSemantics`. This discarded the real controls' focus and text-selection
semantics. The app now adds labels without excluding those descendants; the
controls retain ownership of their actions and focus state. Exclusion remains
appropriate for the glyph text inside keypad buttons, where a spoken operation
name replaces only the visual symbol.

The earlier label and tree-size assertions did not prove screen-reader usability.
The widget suite now also checks focus and activation semantics on a named
titlebar action. A live Orca pass is still required after rebuilding the app.

### Suggested engine regression tests

- Tab between two named buttons: the exported focused state and AT-SPI focus
  event must follow the newly focused node, with one announcement per move.
- Edit an expression and select result text: verify AT-SPI Text contents, caret,
  selection, and corresponding events against Flutter's semantic updates.
- Change a result while focus remains in the editor: verify updated accessible
  text and text-change events without losing editor focus.
- Open and close Settings: verify dialog naming, focus entry and restoration,
  and that the obscured calculator is not navigable through the modal.
- Inspect an otherwise unlabeled Flutter root and nested layout containers:
  structural nodes must not introduce redundant spoken framework names. The
  GTK4 bridge currently falls back to `Flutter view`; assess using the actual
  window title or an unnamed structural root, preserving descendants. Do not
  hide an entire subtree just to suppress a container announcement.

For an engine report capture the app and engine revisions, GTK and Orca versions,
an AT-SPI tree before/after Tab, focus events, and the exact speech. Compare the
same minimal two-button/text-field app under GTK3 and GTK4 where GTK3 registration
works. The reported phrases “Flutter frame” and “Flutter group” still need a live
node-level trace; the fallback name alone does not establish their exact origin.

Tested with Flutter framework revision
`280e8df0ab1f91a87078de00705b61b8d47d8719` and engine artifact
`61dae0cb8f6752dae2404a6c142737f04df2592e` on Wayland.

The engine exports the tree only after the AT-SPI backend is active. Before the
app supplied explicit labels, icon buttons built with Flutter `Tooltip` reached
AT-SPI as unnamed `button` nodes with the tooltip in `description`. For example,
the Calculate control was exported as:

```text
- button: <unnamed> [description: Calculate]
```

Expected behavior is a usable accessible name, because screen readers and
automation commonly locate controls by role and name. The app now supplies
explicit labels as a portable workaround. The focused engine fix should promote
a non-empty tooltip to the GTK accessible label when an actionable semantics
node has no label, while avoiding a duplicated description. That change belongs
in the GTK4 accessibility bridge with a native-tree regression test; it should
remain separate from this app integration.

## GTK3 comparison and engine finding

The same semantic widgets and assertions pass with the GTK4 runner. With the
stock Flutter GTK3 runner on Fedora 44 and AT-SPI/ATK 2.60.6, the application
does not register an accessible tree and emits:

```text
Atk-CRITICAL: atk_socket_embed: assertion 'plug_id != NULL' failed
```

Explicitly loading `gail:atk-bridge`, restarting the user AT-SPI service, and
providing its bus address do not resolve the failure. Other applications remain
visible to AT-SPI and the GTK4 build passes in the same session. The failure is
therefore below the app's Flutter semantics: the GTK3 runner calls
`atk_plug_get_id(view_accessible)` and passes a null ID to `atk_socket_embed`
before the app can be discovered by assistive technology.

Keep the GTK3 native check separate and non-blocking until this runner defect is
fixed upstream. An upstream report should include the Flutter revision, Fedora
and AT-SPI package versions, the command above as a minimal reproduction, the
critical warning, and the successful GTK4 control result.

## Recorded Orca comparison

`tools/record_accessibility.py` records the calculator in a dedicated 1024×768
X11 display, including on a Wayland desktop. The real desktop accessibility and
sound services remain in use. Install `Xvfb`, FFmpeg with PulseAudio input and
VP9/Opus encoders, `pactl`, Python Xlib, and PyGObject with the AT-SPI typelib.
Use the system Python so it can load the distribution's GI bindings.

Install the standalone Orca profile launcher as `orca-test`, or set `ORCA_TEST`
to its executable. The launcher is a separate tool, not bundled with this repo.
It must support `--no-typing-echo`, `--no-mouse`, and `--output-dir`.
It refuses to replace an existing Orca instance unless explicitly requested;
the recorder does not request replacement.

Choose the monitor of the output device on which speech-dispatcher plays Orca:

```sh
pactl list short sources
export ORCA_TEST=/path/to/orca-test.py
export A11Y_AUDIO_SOURCE="$(pactl get-default-sink).monitor"

/usr/bin/python3 tools/record_accessibility.py \
  --binary build/linux/x64/release/bundle/pcalc_express \
  --variant gtk3 --audio-source "$A11Y_AUDIO_SOURCE" \
  --output /tmp/pcalc-orca-gtk3

/usr/bin/python3 tools/record_accessibility.py \
  --binary build/linux-gtk4/x64/release/bundle/pcalc_express \
  --variant gtk4 --audio-source "$A11Y_AUDIO_SOURCE" \
  --output /tmp/pcalc-orca-gtk4
```

Each run saves `screen-reader.webm` with actual monitor audio, `events.jsonl`
with elapsed action/focus timestamps, Orca's disposable-profile logs, and
capture/launcher diagnostics. The keyboard replay clicks the editor, enters
`0x2A`, presses Enter, traverses ten controls with Tab, then three backwards.
`--mode pointer` instead moves across fixed editor/result positions with mouse
review enabled. Coordinates target the current 1024×768 layout; inspect the
video when the layout changes. The pointer path is a hover test, not proof of
keyboard focus. Run each mode separately for both variants.

Use the same app revision, saved settings, voice/rate, and audio device for both
builds. Close other calculator instances first. The harness does not reset your
application preferences or change your default audio routing. A monitor captures
all audio on that output, so keep other apps quiet. Check the recording by
listening: a video with an audio track or a speech debug line alone does not
prove that the correct control was announced. AT-SPI events can also include
other applications on the shared accessibility bus; their process IDs are logged.
Logs can contain desktop text and local paths; review before sharing them.

Compare spoken names, roles, values, traversal order, repeated/missing speech,
and the delay between action, focus event, and audible announcement. Structural
names such as “Flutter group” are useful engine-regression evidence. Keep
missing GTK3 AT-SPI registration visible as a comparison failure rather than
making a visual recording count as an accessibility pass. This replay provides
review evidence; it does not assert a speech transcript or audio-quality score.

### Initial live recorder validation (2026-10-25)

FFmpeg produced a valid VP9/Opus WebM with non-silent monitor audio. This was
capture plumbing validation, not verified screen-reader speech. The desktop's
AT-SPI service returned a stale socket (`Failed to connect to socket`), and the
Orca launcher eventually reported `No Orca ready marker within 30 seconds`.
The scripted app traversal and a GTK3/GTK4 speech comparison therefore remain
unverified. Repair the accessibility session before recording the comparison;
do not mistake unrelated desktop audio for a successful Orca announcement.
