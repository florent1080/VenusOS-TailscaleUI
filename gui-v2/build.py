#!/usr/bin/env python3
"""Builds gui-v2/Tailscale.json, the gui-v2 plugin of this package, from gui-v2/Tailscale/.

The plugin is the "Tailscale" page under Settings > Integrations > UI Plugins > Tailscale. The setup
script installs the built file; building is only needed after changing the page or its translations.

Needs, on the PC (a GX device has no Qt tools unless it runs a Large image):
  - gui-v2's plugin compiler, gui-v2-plugin-compiler.py, of the gui-v2 version the page is written
    for: /opt/victronenergy/gui-v2/ on the GX device, or tools/ in
    https://github.com/victronenergy/gui-v2 at tag v1.3.29 (Venus OS v3.86);
  - Qt's lupdate, lrelease and rcc: on the PATH, or in the directory given with --qt-bin, for
    example the PySide6 package directory after "pip install PySide6-Essentials".

    python gui-v2/build.py --compiler <path>/gui-v2-plugin-compiler.py [--qt-bin <dir>]

The compiler writes its intermediate files next to the sources, so it runs on a temporary copy.
lupdate refreshes the source texts and locations in the .ts files: those are copied back, and the
build warns about any translation still unfinished.
"""

import argparse
import base64
import json
import os
import shutil
import struct
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))

NAME = 'Tailscale'                         # plugin name = source directory = /data/apps/*/<NAME>
PAGE = 'Tailscale_PageSettings.qml'
MIN_GUI = 'v1.3.22'                        # the plugin API of Venus OS v3.85; tested on v1.3.29
MAX_GUI = 'v1.4.2'                         # 1.4.3 has a new plugin API and would refuse the page


def package_version():
    with open(os.path.join(HERE, '..', 'version')) as f:
        return f.read().strip().lstrip('v')


def check(path):
    """Sanity checks of the built file; returns a one-line summary."""
    with open(path, encoding='utf-8') as f:
        data = json.load(f)
    rcc = base64.b64decode(data['resource'])
    if rcc[:4] != b'qres':
        raise SystemExit('not a Qt resource file')
    rcc_version = struct.unpack('>I', rcc[4:8])[0]
    if rcc_version > 3:
        # Qt 6.8 (Venus OS v3.85, v3.86) reads the formats 1 to 3
        raise SystemExit('rcc format %d: too new for gui-v2 1.3 (use an rcc of Qt 6.8, or --format-version 3)'
                         % rcc_version)
    wanted = {'qrc:/%s/%s_%s.qm' % (NAME, NAME, lang) for lang in ('en', 'fr')}
    if not wanted <= set(data['translations']):
        raise SystemExit('translations missing: %s' % sorted(wanted - set(data['translations'])))
    (integration,) = data['integrations']
    expected = {'type': 1, 'url': 'qrc:/%s/%s' % (NAME, PAGE)}
    if {k: integration.get(k) for k in expected} != expected:
        raise SystemExit('unexpected integration %r' % integration)
    return '%s %s, gui-v2 %s to %s, settings page, rcc format %d, %d bytes' % (
        data['name'], data['version'], data['minRequiredVersion'], data['maxRequiredVersion'],
        rcc_version, os.path.getsize(path))


def main():
    parser = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    parser.add_argument('--compiler', required=True, help='gui-v2-plugin-compiler.py')
    parser.add_argument('--qt-bin', help='directory of lupdate, lrelease and rcc')
    args = parser.parse_args()

    env = dict(os.environ)
    if args.qt_bin:
        env['PATH'] = os.path.abspath(args.qt_bin) + os.pathsep + env.get('PATH', '')
    for tool in ('lupdate', 'lrelease', 'rcc'):
        if not shutil.which(tool, path=env['PATH']):
            raise SystemExit('%s not found (PATH or --qt-bin)' % tool)

    src = os.path.join(HERE, NAME)
    out = os.path.join(HERE, NAME + '.json')
    with tempfile.TemporaryDirectory(prefix='tailscale-plugin-') as tmp:
        work = os.path.join(tmp, NAME)
        shutil.copytree(src, work)
        subprocess.run([sys.executable, os.path.abspath(args.compiler),
                        '--name', NAME, '--version', package_version(),
                        '--min-required-version', MIN_GUI, '--max-required-version', MAX_GUI,
                        '--settings', PAGE],
                       cwd=work, env=env, check=True)
        built = os.path.join(work, NAME + '.json')
        if not os.path.exists(built):
            raise SystemExit('the compiler wrote no %s.json' % NAME)
        print(check(built))
        with open(built, 'rb') as f:
            data = f.read().replace(b'\r\n', b'\n')     # the compiler writes text mode (CRLF on Windows)
        with open(out, 'wb') as f:
            f.write(data)
        for name in os.listdir(work):
            if name.endswith('.ts'):
                with open(os.path.join(work, name), 'rb') as f:
                    ts = f.read().replace(b'\r\n', b'\n')
                with open(os.path.join(src, name), 'wb') as f:
                    f.write(ts)
                unfinished = ts.count(b'type="unfinished"')
                if unfinished:
                    print('WARNING: %s: %d unfinished translation(s)' % (name, unfinished))
    print('written', out)


if __name__ == '__main__':
    main()
