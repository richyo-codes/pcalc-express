#!/usr/bin/python3
"""Record a repeatable Orca/Flutter comparison on a dedicated X11 display."""
import argparse
import json
import os
from pathlib import Path
import shutil
import signal
import subprocess
import sys
import time


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--binary', required=True, type=Path)
    parser.add_argument('--variant', required=True, choices=['gtk3', 'gtk4'])
    parser.add_argument('--orca-launcher', default=os.environ.get('ORCA_TEST', 'orca-test'))
    parser.add_argument('--audio-source', required=True, help='PulseAudio/PipeWire monitor source from pactl list short sources')
    parser.add_argument('--output', required=True, type=Path, help='New directory for this recording')
    parser.add_argument('--mode', choices=['keyboard', 'pointer'], default='keyboard')
    args = parser.parse_args()
    from Xlib import X, XK, display
    from Xlib.ext import xtest
    import gi
    gi.require_version('Atspi', '2.0')
    from gi.repository import Atspi, GLib

    for tool in ('ffmpeg', 'Xvfb', 'pactl', args.orca_launcher):
        if not shutil.which(tool):
            parser.error(f'Missing executable: {tool}')
    binary = args.binary.resolve()
    if not os.access(binary, os.X_OK):
        parser.error(f'Not executable: {binary}')
    sources = subprocess.check_output(['pactl', 'list', 'short', 'sources'], text=True)
    if args.audio_source not in [line.split()[1] for line in sources.splitlines()]:
        parser.error('Audio source not found; inspect pactl list short sources')
    args.output.mkdir(parents=True, exist_ok=False)
    import hashlib
    metadata = dict(variant=args.variant, mode=args.mode, resolution=[1024, 768],
                    audio_source=args.audio_source,
                    binary_sha256=hashlib.sha256(binary.read_bytes()).hexdigest(),
                    app_commit=subprocess.check_output(['git', 'rev-parse', 'HEAD'], text=True).strip(),
                    orca_version=subprocess.check_output(['orca', '--version'], text=True).strip())
    (args.output / 'metadata.json').write_text(json.dumps(metadata, indent=2)+'\n')
    processes = []
    files = []
    connection = None
    listener = None
    started = time.monotonic()
    focus_count = 0
    events = (args.output / 'events.jsonl').open('w')
    files.append(events)

    def log(kind, **values):
        events.write(json.dumps(dict(seconds=round(time.monotonic()-started, 3), kind=kind, **values))+'\n')
        events.flush()

    def pause(seconds):
        end = time.monotonic()+seconds
        context = GLib.MainContext.default()
        while time.monotonic() < end:
            while context.pending():
                context.iteration(False)
            time.sleep(.02)

    def launch(command, name, **options):
        output = (args.output / name).open('w')
        files.append(output)
        proc = subprocess.Popen(command, stdout=output, stderr=subprocess.STDOUT, **options)
        processes.append(proc)
        return proc

    def focus_event(event):
        nonlocal focus_count
        if not event.detail1:
            return
        try:
            focus_count += 1
            log('focus', name=event.source.get_name(), role=event.source.get_role_name(),
                pid=event.source.get_process_id())
        except Exception as error:
            log('event-error', error=str(error))

    try:
        read_fd, write_fd = os.pipe()
        try:
            launch(['Xvfb', '-displayfd', str(write_fd), '-screen', '0', '1024x768x24', '-nolisten', 'tcp'],
                   'display.log', pass_fds=(write_fd,))
        finally:
            os.close(write_fd)
        import select
        if not select.select([read_fd], [], [], 15)[0]:
            raise RuntimeError('Xvfb did not become ready')
        with os.fdopen(read_fd) as pipe:
            screen = ':'+pipe.readline().strip()
        env = dict(os.environ, DISPLAY=screen, GDK_BACKEND="x11")
        env.pop("WAYLAND_DISPLAY", None)
        if args.variant == 'gtk3':
            env['GTK_MODULES'] = 'gail:atk-bridge'
        else:
            env['GTK_A11Y'] = 'atspi'
        connection = display.Display(screen)
        listener = Atspi.EventListener.new(focus_event)
        listener.register('object:state-changed:focused')
        command = [args.orca_launcher, '--no-typing-echo', '--output-dir', str(args.output.resolve()/'orca')]
        if args.mode == 'keyboard':
            command.append('--no-mouse')
        command += ['--', str(binary)]
        reader = launch(command, 'launcher.log', env=env)
        # Capture the virtual display; audio remains on the user's real sound server.
        recorder = launch(['ffmpeg', '-nostdin', '-nostats', '-y', '-f', 'x11grab', '-video_size', '1024x768',
            '-framerate', '25', '-i', screen, '-f', 'pulse', '-i', args.audio_source,
            '-c:v', 'libvpx-vp9', '-deadline', 'realtime', '-cpu-used', '6',
            '-c:a', 'libopus', str(args.output/'screen-reader.webm')], 'capture.log', env=env)
        # Wait for the app window rather than counting Orca startup as test time.
        root = connection.screen().root
        window = None
        deadline = time.monotonic()+40
        while time.monotonic() < deadline and reader.poll() is None:
            for candidate in root.query_tree().children:
                title = candidate.get_wm_name() or ''
                identity = str(title) + ' ' + str(candidate.get_wm_class())
                if 'pcalc' in identity.lower() or 'calculator' in identity.lower():
                    window = candidate
                    break
            if window:
                break
            pause(.2)
        if not window:
            if reader.poll() is not None:
                raise RuntimeError('Orca launcher exited before the app became ready; inspect launcher.log and Orca logs')
            raise RuntimeError('Calculator window not found; inspect launcher.log and Orca logs')
        window.configure(x=0, y=0, width=1024, height=768)
        window.set_input_focus(X.RevertToParent, X.CurrentTime)
        connection.sync()
        pause(4)
        if recorder.poll() is not None:
            raise RuntimeError('Recorder exited; inspect capture.log')
        log('ready', variant=args.variant, binary=str(binary), mode=args.mode)

        def click(x, y):
            xtest.fake_input(connection, X.MotionNotify, x=x, y=y)
            xtest.fake_input(connection, X.ButtonPress, 1)
            xtest.fake_input(connection, X.ButtonRelease, 1)
            connection.sync()

        def key(name):
            symbol = XK.string_to_keysym(name)
            code = connection.keysym_to_keycode(symbol)
            if not code:
                raise RuntimeError(f'Unsupported keysym: {name}')
            shift = connection.keycode_to_keysym(code, 0) != symbol
            modifier = connection.keysym_to_keycode(XK.XK_Shift_L)
            if shift:
                xtest.fake_input(connection, X.KeyPress, modifier)
            xtest.fake_input(connection, X.KeyPress, code)
            xtest.fake_input(connection, X.KeyRelease, code)
            if shift:
                xtest.fake_input(connection, X.KeyRelease, modifier)
            connection.sync()

        # These coordinates describe the fixed 1024x768 calculator layout.
        log('action', action='click expression', x=200, y=80)
        click(200, 80)
        control = connection.keysym_to_keycode(XK.XK_Control_L)
        xtest.fake_input(connection, X.KeyPress, control)
        key('a')
        xtest.fake_input(connection, X.KeyRelease, control)
        connection.sync()
        for character in '0x2A':
            key(character)
        key('Return')
        log('action', action='evaluate', expression='0x2A')
        pause(4)
        if args.mode == 'keyboard':
            for name in ['Tab']*10+['ISO_Left_Tab']*3:
                log('action', action=name)
                key(name)
                pause(3)
        else:
            for x, y in [(200, 80), (540, 80), (70, 140), (230, 140), (70, 190), (230, 190)]:
                log('action', action='pointer review', x=x, y=y)
                xtest.fake_input(connection, X.MotionNotify, x=x, y=y)
                connection.sync()
                pause(4)
        pause(3)
        if reader.poll() is not None or recorder.poll() is not None:
            raise RuntimeError('Orca/app or recorder exited during replay')
        log('complete', focus_events=focus_count)
        if not focus_count:
            print('WARNING: No AT-SPI focus events received; recording is not an accessibility pass.', file=sys.stderr)
    finally:
        if listener:
            listener.deregister('object:state-changed:focused')
        if connection:
            connection.close()
        for proc in reversed(processes):
            if proc.poll() is None:
                proc.send_signal(signal.SIGINT)
                try:
                    proc.wait(timeout=10)
                except subprocess.TimeoutExpired:
                    proc.terminate()
                    proc.wait(timeout=5)
        for output in files:
            output.close()
    print(f'Recording and logs: {args.output}')


if __name__ == '__main__':
    def interrupt(signum, frame):
        raise KeyboardInterrupt

    signal.signal(signal.SIGTERM, interrupt)
    signal.signal(signal.SIGHUP, interrupt)
    try:
        main()
    except KeyboardInterrupt:
        sys.exit(130)
    except (RuntimeError, subprocess.CalledProcessError) as error:
        print(f'Recording failed: {error}', file=sys.stderr)
        sys.exit(1)
