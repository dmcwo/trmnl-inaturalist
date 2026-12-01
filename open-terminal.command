#!/bin/zsh
# Double-click from Finder: opens a new Terminal window already cd'd into this project
# with the virtualenv activated, ready for `python build.py ...`.
cd "$(dirname "$0")"
source .venv/bin/activate
exec $SHELL
