#!/usr/bin/env sh
# Install the code-standards rules and skills for any agent (Claude Code,
# opencode, ...). No chezmoi or other dotfile manager required.
#
#   git clone <repo-url> code-standards && cd code-standards && ./install.sh
#
# What it does:
#   1. Clones (or fast-forwards) the repo into $CODE_STANDARDS_HOME, which
#      defaults to $XDG_DATA_HOME/code-standards (XDG spec: ~/.local/share).
#   2. Installs the skills from skills/ into ~/.claude/skills/<name>/SKILL.md
#      (and ~/.config/opencode/skills if that directory exists), rewriting the
#      @CODE_STANDARDS_DIR@ placeholder to the actual install directory.
#
# Environment:
#   CODE_STANDARDS_HOME  install directory (default $XDG_DATA_HOME/code-standards)
#   CODE_STANDARDS_REPO  git URL used for clone/pull (default: the repo the
#                        script runs from, else the GitHub URL below)
#   CODE_STANDARDS_SKIP_PULL=1  do not git pull when the install dir exists
#   CODE_STANDARDS_NO_CLONE=1  when run from a checkout, install from that
#                              checkout instead of cloning into CODE_STANDARDS_HOME
set -eu

DEFAULT_REPO="https://github.com/capimichi/code-standards.git"
SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)

if [ -n "${CODE_STANDARDS_HOME:-}" ]; then
    DEST=$CODE_STANDARDS_HOME
else
    DEST=${XDG_DATA_HOME:-"$HOME/.local/share"}/code-standards
fi

if [ -n "${CODE_STANDARDS_REPO:-}" ]; then
    REPO=$CODE_STANDARDS_REPO
elif [ -d "$SCRIPT_DIR/.git" ]; then
    REPO=$(git -C "$SCRIPT_DIR" remote get-url origin 2>/dev/null || echo "$DEFAULT_REPO")
else
    REPO=$DEFAULT_REPO
fi

if [ -d "$DEST/.git" ]; then
    if [ "${CODE_STANDARDS_SKIP_PULL:-0}" != "1" ]; then
        git -C "$DEST" pull --ff-only
    fi
elif [ -d "$SCRIPT_DIR/skills" ] && [ "${CODE_STANDARDS_NO_CLONE:-0}" = "1" ]; then
    # Run from an existing checkout (e.g. a local clone): install from it.
    DEST=$SCRIPT_DIR
elif [ "$SCRIPT_DIR" != "$DEST" ]; then
    mkdir -p "$(dirname -- "$DEST")"
    git clone --depth 1 "$REPO" "$DEST"
fi

if [ ! -d "$DEST/skills" ]; then
    echo "install.sh: $DEST has no skills/ directory" >&2
    exit 1
fi

# Path written into the installed skills. Inside $HOME use ~/ so the installed
# files stay portable; outside it use the absolute path.
case "$DEST" in
    "$HOME"/*) DISPLAY_DIR="~/${DEST#"$HOME"/}" ;;
    *) DISPLAY_DIR=$DEST ;;
esac

install_skills() {
    target_root=$1
    mkdir -p "$target_root"
    for src in "$DEST"/skills/*/SKILL.md; do
        name=$(basename "$(dirname "$src")")
        mkdir -p "$target_root/$name"
        # sed delimiter: the path may contain / (escaped by using | and a
        # plain replacement built with awk, which avoids escaping issues).
        awk -v dir="$DISPLAY_DIR" '{ gsub(/@CODE_STANDARDS_DIR@/, dir); print }' \
            "$src" > "$target_root/$name/SKILL.md"
    done
}

install_skills "$HOME/.claude/skills"
if [ -d "$HOME/.config/opencode/skills" ]; then
    install_skills "$HOME/.config/opencode/skills"
fi

echo "code-standards installed in $DEST"
echo "skills installed in $HOME/.claude/skills"
echo "Docs: $DEST/README.md"
