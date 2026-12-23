# End-to-end tests

Drives a real KOReader instance with the rakuyomi plugin loaded, through the
KOReader IPC socket, and asserts on what the UI shows. These tests start the
Rust server, open views, and take screenshots, so they are slow and need a
display.

## Requirements

- **Python 3.11-3.13.** `pyproject.toml` allows 3.11 and newer, but
  `pydantic-core` 2.27.2 only ships wheels for CPython 3.11-3.13 and does not
  build on 3.14. `devenv.nix` uses Python 3.13.
- **KOReader plus the plugin**, provided by the `dev` script, which runs
  `nix run .#rakuyomi.koreader-with-plugin`. The driver launches `dev` and
  waits for the IPC socket, so `nix` and the devenv shell (for `dev` and
  `poetry`) need to be available.
- **An X display.** `xvfb-run` works headless; in practice a manual Xvfb
  wrapper was more reliable.

## Running

Run the poetry commands from `e2e-tests/`:

```sh
cd e2e-tests
poetry install --no-root
xvfb-run -a poetry run pytest
```

`devenv.nix` wires the same thing up as `test-e2e`.

Some tests use an LLM to drive the UI. They read `OPENAI_API_KEY`,
`OPENAI_BASE_URL` and `OPENAI_MODEL`, so any OpenAI-compatible endpoint works.
`RAKUYOMI_TEST_INITIALIZATION_TIMEOUT` raises the startup budget, because the
first run builds the server from source.
