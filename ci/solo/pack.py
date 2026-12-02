#!/usr/bin/env python3

import argparse
import os
import subprocess
import sys
import tempfile
from collections import defaultdict
from pathlib import Path


GLIBC_ABI = {
    'ld-linux-x86-64.so.2',
    'libanl.so.1',
    'libc.so.6',
    'libdl.so.2',
    'libm.so.6',
    'libmvec.so.1',
    'libnsl.so.1',
    'libpthread.so.0',
    'libresolv.so.2',
    'librt.so.1',
    'libutil.so.1',
}

GLVND = (
    'libEGL.so.1',
    'libGL.so.1',
    'libGLX.so.0',
    'libOpenGL.so.0',
    'libGLESv1_CM.so.1',
    'libGLESv2.so.2',
    'libGLdispatch.so.0',
)


def elf_field(field, path):
    return subprocess.check_output(['patchelf', f'--print-{field}', path], text=True).strip()


def collect_libraries(guest, library_path, glvnd_dir, store_dir):
    search = f"{guest.parent / 'lib'}:{library_path}:{glvnd_dir}"
    roots = [guest, *(glvnd_dir / name for name in GLVND)]
    listing = subprocess.check_output(
        ['lddtree', '-l', *roots],
        env={**os.environ, 'LD_LIBRARY_PATH': search},
        text=True,
    )
    by_name = {}
    by_file = defaultdict(set)
    for path in map(Path, dict.fromkeys(listing.splitlines())):
        if path == guest or path.name in GLIBC_ABI:
            continue
        if not path.is_absolute():
            raise ValueError(f'lddtree: unresolved dependency {path}')
        source = path.resolve(strict=True)
        if not source.is_relative_to(store_dir):
            raise ValueError(f'lddtree: dependency outside the Nix store: {source}')
        for alias in filter(None, (path.name, elf_field('soname', source))):
            if any(char in alias for char in '/,='):
                raise ValueError(f'{source}: unsupported bundle name {alias!r}')
            if by_name.setdefault(alias, source) != source:
                raise ValueError(f'{alias}: conflicting sources {by_name[alias]} and {source}')
            by_file[source].add(alias)
    return by_file, by_name


def stage_image(source, target, providers, store_dir):
    subprocess.run(['strip', '--strip-unneeded', '-o', target, source], check=True)
    edits = []
    for name in elf_field('needed', source).splitlines():
        dependency = Path(name)
        alias = dependency.name
        if '/' in name and alias not in GLIBC_ABI:
            if not dependency.is_absolute():
                raise ValueError(f'{source}: unsupported dependency path {name!r}')
            resolved = dependency.resolve(strict=True)
            alias = elf_field('soname', resolved) or alias
            if providers.get(alias) != resolved:
                raise ValueError(f'{source}: {name} does not match the bundled provider')
        elif alias not in GLIBC_ABI and alias not in providers:
            raise ValueError(f'{source}: missing bundled dependency {alias}')
        if alias != name:
            edits.extend(['--replace-needed', name, alias])
    original = [entry for entry in elf_field('rpath', source).split(':') if entry]
    remaining = [entry for entry in original if not Path(entry).is_relative_to(store_dir)]
    if remaining != original:
        edits.extend(['--set-rpath', ':'.join(remaining)] if remaining else ['--remove-rpath'])
    if edits:
        subprocess.run(['patchelf', *edits, target], check=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for arg in ('guest', 'stub', 'packer', 'glvnd-dir', 'store-dir', 'output'):
        parser.add_argument(f'--{arg}', type=Path, required=True)
    parser.add_argument('--library-path', required=True)
    args = parser.parse_args()

    guest = args.guest.resolve(strict=True)
    libraries, providers = collect_libraries(guest, args.library_path, args.glvnd_dir, args.store_dir)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    manifest = []

    with tempfile.TemporaryDirectory() as work:
        work = Path(work)
        stub, program = work / 'stub', work / 'guest'
        subprocess.run(['strip', '--strip-unneeded', '-o', stub, args.stub], check=True)
        stage_image(guest, program, providers, args.store_dir)
        command = [sys.executable, args.packer, '--stub', stub, '--program',
                   f'selfprivacy={program}', '--output', args.output]
        for source, aliases in sorted(libraries.items(), key=lambda item: min(item[1])):
            aliases = sorted(aliases)
            target = work / aliases[0]
            stage_image(source, target, providers, args.store_dir)
            names = ','.join(aliases)
            command.extend(['--library', f'{names}={target}'])
            origin = source.relative_to(args.store_dir).parts[0].split('-', 1)[1]
            manifest.append(f'{names}\t{origin}')
        subprocess.run(command, check=True)

    manifest_file = args.output.parent / 'share/solo/bundled-libraries.tsv'
    manifest_file.parent.mkdir(parents=True, exist_ok=True)
    manifest_file.write_text('soname\tnix-package\n' + '\n'.join(manifest) + '\n', encoding='utf-8')


if __name__ == '__main__':
    main()
