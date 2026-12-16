#!/usr/bin/env bash
# PostToolUse hook for Edit/Write. Fast feedback on the file just changed:
#  - auto-corrects safe RuboCop offenses and reports the rest
#  - runs the matching spec so regressions surface immediately
# Exit 2 = feed stderr back to Claude as something it must act on.
set -uo pipefail
input=$(cat)
path=$(printf '%s' "$input" | jq -r '.tool_input.file_path // empty')
[ -z "$path" ] && exit 0
cd "${CLAUDE_PROJECT_DIR:-$PWD}"
rel=${path#"$PWD"/}
[[ "$rel" == *.rb ]] || exit 0
[ -f "$rel" ] || exit 0

status=0
out=$(bin/rubocop -a --force-exclusion --format simple "$rel" 2>&1) || status=$?
if [ $status -ne 0 ]; then
  echo "RuboCop offenses remain in $rel after autocorrect. Fix them before continuing:" >&2
  echo "$out" | tail -n 30 >&2
  exit 2
fi

# Map app/models/post.rb -> spec/models/post_spec.rb,
#     app/controllers/posts_controller.rb -> spec/requests/posts_spec.rb,
#     anything else under app/ -> spec/<same path>_spec.rb
spec_file=""
case "$rel" in
  spec/*_spec.rb) spec_file="$rel" ;;
  app/controllers/*_controller.rb) base=$(basename "$rel" _controller.rb); spec_file="spec/requests/${base}_spec.rb" ;;
  app/*) spec_file="spec/${rel#app/}"; spec_file="${spec_file%.rb}_spec.rb" ;;
  lib/*) spec_file="spec/${rel#lib/}"; spec_file="${spec_file%.rb}_spec.rb" ;;
esac
if [ -n "$spec_file" ] && [ -f "$spec_file" ]; then
  tout=$(COVERAGE=false bin/rspec "$spec_file" 2>&1) || {
    echo "Specs in $spec_file fail after your change to $rel:" >&2
    echo "$tout" | grep -vE '^\s*$' | tail -n 40 >&2
    exit 2
  }
elif [[ "$rel" == app/models/* || "$rel" == app/controllers/* || "$rel" == lib/*/*.rb ]] && [[ "$rel" != *application_* ]]; then
  echo "No spec found at $spec_file. Every model/controller/lib class needs one." >&2
  exit 2
fi
exit 0
