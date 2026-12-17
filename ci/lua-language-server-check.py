#!/usr/bin/env python3
from argparse import ArgumentParser
from pathlib import Path
from dataclasses import dataclass
from tempfile import TemporaryDirectory
from urllib.parse import unquote
from typing import Any, Dict, List, NoReturn, Tuple
import json
import os
import shutil
import sys 
import subprocess

@dataclass
class Location:
    line: int
    character: int

    @staticmethod
    def from_json(json: Dict[Any, Any]) -> 'Location':
        return Location(
            line=json['line'],
            character=json['character'],
        )

@dataclass
class Diagnostic:
    code: str
    message: str
    range: Tuple[Location, Location]

    @staticmethod
    def from_json(json: Dict[Any, Any]) -> 'Diagnostic':
        range_start = Location.from_json(json['range']['start'])
        range_end = Location.from_json(json['range']['end'])

        return Diagnostic(
            code=json['code'],
            message=json['message'],
            range=(range_start, range_end),
        )

def main(project_path: Path) -> None:
    if not project_path.is_dir():
        print(f' {project_path} is not a directory', file=sys.stderr)
        sys.exit(1)

    file_diagnostics = collect_diagnostics(project_path)

    if len(file_diagnostics) > 0:
        print(f'❌ Found problems in {len(file_diagnostics)} files:')
    else:
        print('✔️ No problems found!')

    for file, diagnostics in file_diagnostics.items():
        print(f'📄 {str(file)}:')

        for diagnostic in diagnostics:
            print(
                f'- {diagnostic.range[0].line}:{diagnostic.range[0].character}'
                '-'
                f'{diagnostic.range[1].line}:{diagnostic.range[1].character}'
                ': '
                f'{diagnostic.message} ({diagnostic.code})'
            )
        
        print()
    
    exit_code = 2 if len(file_diagnostics) > 0 else 0
    sys.exit(exit_code)

def collect_diagnostics(project_path: Path) -> Dict[Path, List[Diagnostic]]:
    with TemporaryDirectory() as temporary_dir:
        temporary_dir_path = Path(temporary_dir)
        log_path = temporary_dir_path / 'check.json'
        luarc_ci_path = project_path / '.luarc.ci.json'

        project_copy_target = temporary_dir_path / project_path.name
        luarc_copy_target = project_copy_target / '.luarc.json'

        shutil.copytree(project_path, project_copy_target, ignore=lambda src, names: ['.luarc.json'] if '.luarc.json' in names else [])
        shutil.copy(luarc_ci_path, luarc_copy_target)

        # Resolve the binary to an absolute path: a bare name would be looked up
        # through PATH at exec time, which is both a partial-executable-path
        # warning and a way to run something unintended.
        lua_language_server = shutil.which('lua-language-server')
        if lua_language_server is None:
            print(' lua-language-server is not installed or not on PATH', file=sys.stderr)
            sys.exit(1)

        # `--check_format=json` is what makes the report land in <logpath>/check.json;
        # without it only the human-readable log is written and the report is lost.
        # The executable is the one resolved above and each argument is a path
        # built here; the caller's own `project_path` only reached `copytree`.
        result = subprocess.run([  # nosec B603
            lua_language_server,
            '--check', str(project_copy_target),
            '--logpath', str(temporary_dir_path),
            '--check_format=json',
        ], stdout=subprocess.DEVNULL)

        # LuaLS exits 1 when it finds diagnostics, so that status is a normal
        # outcome here, not a failure. Anything else is a crash - including a
        # negative status, which is how a signal-terminated child reports and
        # would otherwise fall through to "no problems found".
        if result.returncode not in (0, 1):
            print(f' lua-language-server failed with exit status {result.returncode}', file=sys.stderr)
            sys.exit(1)

        # A missing or unreadable report after a run that reported findings means
        # the result was lost, not that the tree is clean. Failing open here would
        # turn a broken tool into a passing gate.
        def report_lost(reason: str) -> 'NoReturn':
            print(f' lua-language-server produced no usable report: {reason}', file=sys.stderr)
            sys.exit(1)

        if result.returncode == 1 and not log_path.exists():
            report_lost(f'{log_path} was not written')

        if not log_path.exists():
            return {}

        with open(log_path) as log:
            try:
                reported = json.load(log)
            except json.JSONDecodeError as err:
                report_lost(f'{log_path} is not valid JSON: {err}')

        # An empty run is written as a JSON array, not an object, so normalise it
        # before treating the report as a mapping of file to diagnostics.
        if not isinstance(reported, dict):
            if result.returncode == 1 and reported:
                report_lost(f'unexpected report shape {type(reported).__name__}')

            return {}

        diagnostics: Dict[Path, List[Diagnostic]] = {}
        for source_uri, entries in reported.items():
            # Keys are absolute `file://` URIs. Stripping the scheme has to happen
            # before the containment check, otherwise every path still starts with
            # `file:` and looks foreign to the temporary tree.
            # The URI is percent-encoded, so a temporary directory containing a
            # space or other reserved character arrives as %20 and would not match
            # the real path.
            source_path = Path(unquote(source_uri.removeprefix('file://')))

            # LuaLS also reports its own internal files, so drop anything outside
            # the project tree.
            # Compare resolved paths: `..` is not normalised by `is_relative_to`,
            # so a lexical check would accept `/tmp/x/../etc/passwd`.
            if not source_path.resolve().is_relative_to(temporary_dir_path.resolve()):
                continue

            diagnostics[source_path.relative_to(temporary_dir_path)] = [
                Diagnostic.from_json(entry) for entry in entries
            ]

        return diagnostics

def create_argument_parser() -> ArgumentParser:
    parser = ArgumentParser()
    parser.add_argument('project_path', type=Path)

    return parser

if __name__ == '__main__':
    parser = create_argument_parser()
    args = parser.parse_args()

    main(**vars(args))
