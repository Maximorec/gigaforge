# Offline regression checks

The reference environment is Linux x86-64, CPython 3.12.16, Git and Node
24.24.0. Use a fresh virtual environment from the repository root:

```sh
python3.12 -m venv .venv
. .venv/bin/activate
python -m pip install --only-binary=:all: --require-hashes -r ci/offline.lock
python -m pip check
python -I scripts/check_offline.py
```

Installation may download wheels. For an offline install, add
`--no-index --find-links=/path/to/wheels` with a prefilled wheelhouse.
The runner never installs the project, a browser or missing test dependencies.

## What runs

- **Default:** `python -m gigaforge.cli agents --json` must produce a unique
  catalog with the three core roles. Then run all of `tests/offline`, the
  focused native tests listed in `scripts/check_offline.py`, and every
  `scripts/test_*.js` with Node. Use `--suite python` or `--suite js` to
  isolate a failure. No npm install is needed.
- **Qt:** run the commands below for offscreen component checks
  (`tests/test_*_qml.py`) and the Jubilee canvas tests. This uses the
  software renderer; it does not exercise the Windows launcher or GPU.

```sh
python -m pip install --only-binary=:all: --require-hashes -r ci/qt.lock
python -m pip check
python -I scripts/check_offline.py --suite qt
```

A nonzero child exit, timeout, empty test run or skipped pytest case fails
the command. Tests use synthetic inputs, local Git worktrees and SQLite.
The native subset uses fakes for provider traffic, including the two
`test_cli_live_commands` cases. It deliberately avoids the full runtime's
LangGraph and Chromium startup checks in `tests/conftest.py`. These locks
cover testing only. They are **not** a production install or a test of
other Python versions, live inference, model quality or the full suite.

## Isolation and maintenance

The runner copies source and UI files into a temporary directory, without
a Git checkout, local dotenv files or saved traces. Child processes get a
fresh home and an allowlisted environment. Git is limited to file transport.
A Python audit hook rejects common DNS, connect and send events and flags
attempts even if caught. This is a regression guard, not a network sandbox:
it does not constrain Node, native libraries or children replacing Python's
startup path. Run only trusted source. No provider keys are needed.

To refresh either lock, review the matching `.in` against `pyproject.toml`.
On the reference platform with uv 0.13.13:

```sh
for suite in offline qt; do
  uv pip compile "ci/$suite.in" --python-version 3.12 --only-binary=:all: \
    --generate-hashes --no-annotate --no-header --upgrade -o "ci/$suite.lock"
done
```

Review the lock diff and run both commands from a new environment.
