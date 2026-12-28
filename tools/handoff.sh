#!/bin/bash
# Read-only recovery, including uncommitted files after a provider stops mid-edit.
set -eu
cd "$(dirname "$0")/.."
cat AGENTS.md BACKLOG.md
printf '\nCheckout %s\n' "$PWD"
git status --short --branch --untracked-files=all
git log -5 --oneline
git diff --stat HEAD
printf '\nInspect git diff HEAD and untracked files before continuing. Run bash tools/check.sh to verify.\n'
