#!/usr/bin/env bash

set -euo pipefail

usage() {
  echo "Usage: $0 --staged | --range [from-ref] [to-ref] | --all" >&2
  exit 1
}

if [ "$#" -eq 0 ]; then
  usage
fi

repo_root=$(git rev-parse --show-toplevel)
cd "$repo_root"

changed_files=()
scan_mode=""
range_from=""
range_to=""
theme_definition_roots=(
  "lib/theme/"
)

collect_changed_files() {
  while IFS= read -r file_path; do
    if [ -n "$file_path" ]; then
      changed_files+=("$file_path")
    fi
  done
}

is_theme_definition_allowlisted() {
  local file_path="$1"

  for allowed_path in "${theme_definition_roots[@]}"; do
    if [[ "$file_path" == "$allowed_path"* ]]; then
      return 0
    fi
  done

  return 1
}

report_matches() {
  local severity="$1"
  local heading="$2"
  local file_path="$3"
  local matches="$4"

  echo "$severity: $heading"
  echo "  $file_path"
  while IFS= read -r match_line; do
    if [ -n "$match_line" ]; then
      echo "    $match_line"
    fi
  done <<< "$matches"
}

case "$1" in
  --staged)
    scan_mode="staged"
    shift
    collect_changed_files < <(
      git diff --cached --name-only --diff-filter=ACMR -- '*.dart'
    )
    ;;
  --range)
    scan_mode="range"
    if [ "$#" -ne 3 ]; then
      usage
    fi
    range_from="$2"
    range_to="$3"
    collect_changed_files < <(
      git diff --name-only --diff-filter=ACMR "$range_from" "$range_to" -- '*.dart'
    )
    ;;
  --all)
    scan_mode="all"
    shift
    collect_changed_files < <(find lib -name '*.dart' -type f | sort)
    ;;
  *)
    usage
    ;;
esac

if [ "${#changed_files[@]}" -eq 0 ]; then
  echo "No changed Dart files to check for policy violations."
  exit 0
fi

echo "Checking changed Dart files for UI policy violations:"
printf '  %s\n' "${changed_files[@]}"

error_count=0
warning_count=0

# A name that does not only end in the pattern: ZIcons is not Icons.
word_start='(^|[^[:alnum:]_])'
material_buttons='(BackButton|CloseButton|CupertinoButton|CupertinoDialogAction|CupertinoActionSheetAction|CupertinoNavigationBarBackButton|DrawerButton|DropdownButton|DropdownButtonFormField|ElevatedButton|EndDrawerButton|FilledButton|FloatingActionButton|IconButton|MaterialButton|OutlinedButton|PopupMenuButton|RawMaterialButton|SegmentedButton|TextButton|ToggleButtons)'

block_in_file() {
  local file_path="$1"
  local heading="$2"
  local pattern="$3"
  local matches

  matches=$(grep -nE "$pattern" "$file_path" || true)
  if [ -n "$matches" ]; then
    report_matches "ERROR" "$heading" "$file_path" "$matches"
    error_count=$((error_count + 1))
  fi
}

for file_path in "${changed_files[@]}"; do
  if [[ "$file_path" != lib/*.dart ]]; then
    continue
  fi

  if [[ "$file_path" == lib/features/* ]]; then
    block_in_file "$file_path" \
      "Features use the sheets and notes of lib/ui/" \
      "${word_start}(showModalBottomSheet|showDialog|showSnackBar|SnackBar)([^[:alnum:]_]|$)"
    block_in_file "$file_path" \
      "Features use the icons of lib/ui/" \
      "${word_start}(Icons|CupertinoIcons)\."
    block_in_file "$file_path" \
      "Features use the buttons of lib/ui/" \
      "${word_start}${material_buttons}(<[^(]*>)?(\.[[:alnum:]_]+)?\("
    block_in_file "$file_path" \
      "Features take radius, motion and type from the theme" \
      "${word_start}(BorderRadius\.circular|Duration\([[:space:]]*milliseconds:|fontSize:)"
  elif [[ "$file_path" == lib/ui/* ]]; then
    block_in_file "$file_path" \
      "Components use their own icons" \
      "${word_start}(Icons|CupertinoIcons)\."
  fi

  if [[ "$file_path" != lib/ui/haptics.dart &&
    "$file_path" != lib/services/live_activity_service.dart ]]; then
    block_in_file "$file_path" \
      "Vibrations go through lib/ui/haptics.dart, which Profile switches off" \
      "${word_start}HapticFeedback\."
  fi

  with_opacity_matches=$(grep -nE '\.withOpacity\(' "$file_path" || true)
  if [ -n "$with_opacity_matches" ]; then
    report_matches \
      "ERROR" \
      "Deprecated color API usage; replace with withValues(alpha: ...)" \
      "$file_path" \
      "$with_opacity_matches"
    error_count=$((error_count + 1))
  fi

  if ! is_theme_definition_allowlisted "$file_path"; then
    raw_color_matches=$(grep -nE '\b(Colors|CupertinoColors)\.' "$file_path" || true)
    if [ -n "$raw_color_matches" ]; then
      report_matches \
        "ERROR" \
        "Raw framework color usage is only allowed in lib/theme/" \
        "$file_path" \
        "$raw_color_matches"
      error_count=$((error_count + 1))
    fi

    hardcoded_color_matches=$(grep -nE 'Color\(0x[0-9A-Fa-f]+\)|Color\.fromARGB\([[:space:]]*[0-9]+[[:space:]]*,[[:space:]]*[0-9]+[[:space:]]*,[[:space:]]*[0-9]+[[:space:]]*,[[:space:]]*[0-9]+[[:space:]]*\)|Color\.fromRGBO\([[:space:]]*[0-9]+[[:space:]]*,[[:space:]]*[0-9]+[[:space:]]*,[[:space:]]*[0-9]+[[:space:]]*,[[:space:]]*(0(\.[0-9]+)?|1(\.0+)?)' "$file_path" || true)
    if [ -n "$hardcoded_color_matches" ]; then
      report_matches \
        "ERROR" \
        "Hardcoded color constructors are only allowed in lib/theme/" \
        "$file_path" \
        "$hardcoded_color_matches"
      error_count=$((error_count + 1))
    fi

    raw_style_matches=$(grep -nE '\b(TextStyle|TextTheme|ColorScheme|ThemeData)\(' "$file_path" || true)
    if [ -n "$raw_style_matches" ]; then
      report_matches \
        "ERROR" \
        "Theme-only styling: text and theme definitions must live in lib/theme/" \
        "$file_path" \
        "$raw_style_matches"
      error_count=$((error_count + 1))
    fi
  fi

  inline_text_matches=$(grep -nE "Text\(\s*(const\s+)?['\"]|label:\s*['\"]|placeholder:\s*['\"]|semanticLabel:\s*['\"]|tooltip:\s*['\"]" "$file_path" || true)
  if [ -n "$inline_text_matches" ]; then
    report_matches \
      "WARNING" \
      "Likely inline user-facing strings; prefer centralizing strings in the next refactor" \
      "$file_path" \
      "$inline_text_matches"
    warning_count=$((warning_count + 1))
  fi

done

if [ "$warning_count" -gt 0 ]; then
  echo "Policy warnings: $warning_count"
fi

if [ "$error_count" -gt 0 ]; then
  echo "Policy errors: $error_count"
  exit 1
fi

echo "No blocking UI policy violations found."
