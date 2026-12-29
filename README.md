# Smog

A city simulation game to learn game AI, made with Godot 4.8, GDScript and C++.

**Status:** C++ setup and a test class. There is no game to play yet.

## Requirements

- Godot 4.8
- Python 3
- A C++ compiler: Xcode Command Line Tools (macOS), GCC (Linux), or Visual Studio with C++ (Windows)

## Setup

```bash
git submodule update --init
python3 -m venv .venv
source .venv/bin/activate
python -m pip install scons
```

On Windows, use `py -m venv .venv` and `.venv\Scripts\activate`.

## Build

| System | Command |
| --- | --- |
| macOS (Apple silicon) | `scons platform=macos arch=arm64 target=template_debug` |
| Linux | `scons platform=linux arch=x86_64 target=template_debug` |
| Windows | `scons platform=windows arch=x86_64 target=template_debug` |

For a release build, use `target=template_release`.

## Run

Build first. Then open `game/project.godot` in Godot.

Test, after you open the project one time:

```bash
godot --headless --path game res://tests/probe_test.tscn
```

The last line must be `Failures: 0`.

## Documentation

Install [Doxygen](https://www.doxygen.nl), then run this command in the project folder:

```bash
doxygen
```

Open `docs/html/index.html`. For the GDScript classes, press F1 in the Godot editor.

## Folders

- `game/`: the Godot project
- `game/assets/`: models, textures and sounds (submodule)
- `src/`: the C++ code
- `godot-cpp/`: the C++ library for Godot (submodule)
