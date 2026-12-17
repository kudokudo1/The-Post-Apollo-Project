.pragma library

function mode(label, context) {
    const value = context || {};
    if (label !== "CHANGES BEFORE // COMMIT" || value.source !== "GitChangesService"
            || value.operation !== "commit" || !Array.isArray(value.arguments))
        return "";
    return value.arguments[1] === "1" ? "commit-amend"
        : value.arguments[1] === "0" ? "commit-create" : "";
}

// One read-only recipe for admission and dispatch. Use Git's real index path
// (including linked worktrees/GIT_INDEX_FILE); make absent and unreadable
// distinct. Include a split index backing file if active. No message, hash
// input, worktree path or index contents are printed outside the subshell.
function shellFunction() {
    return [
        'commit_create_witness() (',
        '  set -o pipefail',
        '  bed="$(git -C "$1" rev-parse --show-toplevel --absolute-git-dir 2>/dev/null)" || exit 1',
        '  head_name="$(git -C "$1" symbolic-ref -q HEAD 2>/dev/null)" || head_name=""',
        '  head_oid="$(git -C "$1" rev-parse --verify "HEAD^{commit}" 2>/dev/null)" || head_oid=""',
        '  if [ -z "$head_oid" ]; then',
        '    [ -n "$head_name" ] || exit 1',
        '    git -C "$1" show-ref --verify --quiet "$head_name" 2>/dev/null; ref_rc=$?',
        '    [ "$ref_rc" -eq 1 ] || exit 1',
        '    head_oid=UNBORN',
        '  fi',
        '  index_file="$(git -C "$1" rev-parse --path-format=absolute --git-path index 2>/dev/null)" || exit 1',
        '  [ -n "$index_file" ] || exit 1',
        '  sign_default=unbound; sign_format=""; signing_key=""',
        '  if [ "$3" = "amend" ]; then',
        '    sign_default="$(git -C "$1" config --bool --get commit.gpgSign 2>/dev/null)"; sign_status=$?',
        '    if [ "$sign_status" -eq 1 ]; then sign_default=false; elif [ "$sign_status" -ne 0 ]; then exit 1; fi',
        '    case "$sign_default" in true|false) ;; *) exit 1 ;; esac',
        '    sign_format="$(git -C "$1" config --get gpg.format 2>/dev/null)"; format_status=$?',
        '    [ "$format_status" -le 1 ] || exit 1',
        '    signing_key="$(git -C "$1" config --get user.signingkey 2>/dev/null)"; key_status=$?',
        '    [ "$key_status" -le 1 ] || exit 1',
        '  fi',
        '  if [ "$2" = "staging" ]; then',
        '    {',
        '      printf "%s\\0%s\\0%s\\0%s\\0%s\\0%s\\0%s\\0" "$bed" "$head_name" "$head_oid" "$index_file" "$sign_default" "$sign_format" "$signing_key"',
        '      git -C "$1" ls-files --stage -z 2>/dev/null || exit 1',
        '      printf "\\0"',
        '      git -C "$1" diff --cached --raw --no-renames --no-ext-diff --no-textconv -z 2>/dev/null || exit 1',
        '    } | sha256sum',
        '    exit $?',
        '  fi',
        '  if [ ! -e "$index_file" ] && [ ! -L "$index_file" ]; then',
        '    index_oid=ABSENT',
        '  else',
        '    [ -f "$index_file" ] || exit 1',
        '    index_oid="$(git -C "$1" hash-object --no-filters -- "$index_file" 2>/dev/null)" || exit 1',
        '  fi',
        '  shared_file="$(git -C "$1" rev-parse --path-format=absolute --shared-index-path 2>/dev/null)" || exit 1',
        '  shared_oid=ABSENT',
        '  if [ -n "$shared_file" ]; then',
        '    case "$shared_file" in /*) ;; *) shared_file="$1/$shared_file" ;; esac',
        '    [ -f "$shared_file" ] || exit 1',
        '    shared_oid="$(git -C "$1" hash-object --no-filters -- "$shared_file" 2>/dev/null)" || exit 1',
        '  fi',
        '  fingerprint="$(printf "%s\\0%s\\0%s\\0%s\\0%s\\0%s\\0%s\\0%s\\0%s\\0%s\\0" "$bed" "$head_name" "$head_oid" "$index_file" "$index_oid" "$shared_file" "$shared_oid" "$sign_default" "$sign_format" "$signing_key" | sha256sum)" || exit 1',
        '  printf "%s %s\\n" "${fingerprint%% *}" "$sign_default"',
        ')'
    ].join("\n");
}
