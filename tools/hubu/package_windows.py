"""Create a portable editable Windows release in a new ZIP. Run after check_windows.ps1."""
from argparse import ArgumentParser
from hashlib import file_digest
from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED, ZIP_STORED

ROOT = Path(__file__).resolve().parents[2]
TOP = 'HUBU-Explore/'
EXE = 'build/windows/HUBU-Explore.exe'
FILES = [
    'project.godot', 'export_presets.cfg', '.gitignore', 'README.md', 'DEVELOPMENT.md',
    'HUBU.md', 'CHARACTER.md', 'build/.gdignore', 'docs/.gdignore', EXE,
]
DIRECTORIES = {
    'assets': {'.tres', '.png', '.svg', '.glb', '.ogg', '.import', '.uid'},
    'scripts': {'.gd', '.uid'},
    'shaders': {'.gdshader', '.gdshaderinc', '.uid'},
    'scenes': {'.tscn', '.tres', '.uid'},
    'tests': {'.gd', '.uid', '.json', '.ps1'},
    'tools/hubu': {'.py', '.gd', '.uid'},
    'docs/hubu': {'.md', '.html', '.png', '.mp4', '.txt', '.json'},
}


def gather():
    names = set(FILES)
    for folder, extensions in DIRECTORIES.items():
        for path in (ROOT / folder).rglob('*'):
            if not path.is_file():
                continue
            rel = path.relative_to(ROOT)
            if path.name != '.gdignore' and path.suffix.lower() not in extensions:
                continue
            if any(p in ('.godot', '__pycache__', '.git') for p in rel.parts):
                continue
            if not path.resolve().is_relative_to(ROOT):
                raise ValueError(f'Outside project: {rel}')
            if rel.parts[:3] == ('docs', 'hubu', 'character'):
                if rel.parts[3] not in ('before', 'after', 'index.html', 'compare.png'):
                    continue
            names.add(rel.as_posix())
    for name in names:
        path = ROOT / name
        if not path.is_file() or not path.resolve().is_relative_to(ROOT):
            raise FileNotFoundError(name)
    return sorted(names)


def package(destination):
    names = gather()
    destination.parent.mkdir(parents=True, exist_ok=True)
    # Exclusive creation protects an earlier release until QA has passed.
    with ZipFile(destination, 'x', compression=ZIP_DEFLATED, compresslevel=6) as archive:
        for name in names:
            method = ZIP_STORED if name.endswith(('.png', '.mp4')) else ZIP_DEFLATED
            archive.write(ROOT / name, TOP + name, compress_type=method)
    with ZipFile(destination, 'r') as archive:
        if archive.namelist() != [TOP + n for n in names]:
            raise ValueError('Archive contents do not match the project')
        for name in names:
            with archive.open(TOP + name) as source, (ROOT / name).open('rb') as project:
                actual = file_digest(source, 'sha256').hexdigest()
                if actual != file_digest(project, 'sha256').hexdigest():
                    raise ValueError('File mismatch: ' + name)
                if name in (EXE, 'assets/models/characters/kai.glb', 'assets/animations/student.tres'):
                    print(name, actual)
    print(f'ZIP verified: {len(names)} files, {destination.stat().st_size:,} bytes')


if __name__ == '__main__':
    parser = ArgumentParser(description=__doc__)
    parser.add_argument('destination', type=Path, help='New ZIP filename')
    package(parser.parse_args().destination)
