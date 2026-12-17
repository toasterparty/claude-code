# Facere (fac.py)
Before writing a `fac.py`, read `1-getting-started.md`, `2-fac-py.md`, and `7-best-practices.md` of the installed Facere's docs, in the directory this prints:
```sh
d=$(mktemp -d) && echo 'import facere, pathlib; print(pathlib.Path(facere.__file__).with_name("doc"))' > "$d/fac.py" && fac -C "$d" --list; rm -r "${d:?}"
```

A repository's own style guide for `fac.py` outranks this file, as `languages/common.md` says of every convention.

- Run the file with `fac`, never `python3 fac.py`.
- `fac.py` is a project's developer interface only where the user asked for it or one already exists. The Makefile stays the default, and a project never has both.
- Write a task for anything cargo, uv, or npm already builds incrementally, and a rule where Facere can know every input.
- Start each docstring with a sentence that stands alone. Reasoning goes in maintainer docs.
- `install` means one-time setup, as in a Makefile, and deploying to a host is named `deploy`. Otherwise use the target names of `practices/repo-structure.md`.
- A task takes its arguments through `fac.Args`. The rule of `languages/python.md` to parse arguments with `click` does not apply in a `fac.py`.
- Set a floor with `fac.minimum_version("X.Y")`, though page 7 says to omit it, and never an exact pin: Facere is installed once per machine, so two projects pinned to different versions cannot both work. Write an `upgrade` task so that it never raises the floor past the installed version.
