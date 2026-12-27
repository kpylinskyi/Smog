#!/usr/bin/env python
# This file is Python. SCons runs it and gives it functions such as SConscript.

env = SConscript("godot-cpp/SConstruct", {"api_version": "4.8"})

env.Append(CPPPATH=["src/"])
sources = Glob("src/*.cpp") + Glob("src/*/*.cpp")

# A development build adds ".dev" to the name. Remove it, so that
# smog.gdextension can use one file name for both build types.
suffix = env["suffix"].replace(".dev", "")

library = env.SharedLibrary(
    "game/bin/libsmog" + suffix + env["SHLIBSUFFIX"],
    source=sources,
)

Default(library)
