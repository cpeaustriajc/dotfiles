#!/usr/bin/env bash
# Claude Code status line.
#
#   row 1  place, branch, PR, ports, agent, output style, vim mode
#   row 2  model, context bar, cache hit rate, session time
#   row 3  5-hour rate limit
#   row 4  weekly rate limit
#
# Each show_* function adds segments; the layout section turns them into rows.
# The host cuts rows at the terminal width, so when space is short the layout
# drops segments itself, highest priority number first.
#
# Runs on macOS bash 3.2: no associative arrays, mapfile or ${x,,}.

# Character-based ${#var} and substrings, for the bars.
[ -n "${LC_ALL:-}" ] || export LC_ALL=en_US.UTF-8

input=$(cat)
command -v jq >/dev/null 2>&1 || { printf 'statusline: install jq'; exit 0; }

config_dir=${CLAUDE_CONFIG_DIR:-$HOME/.claude}
cache_dir="${XDG_CACHE_HOME:-$HOME/.cache}/claude-statusline"
mkdir -p "$cache_dir" 2>/dev/null
now=$(date +%s)

# --- Payload ---------------------------------------------------------------
# One jq call sets every variable. worktree, pr, effort, fast_mode and
# rate_limits are present only when they apply; resets_at is epoch seconds.
eval "$(printf '%s' "$input" | jq -r '
  def text: if . == null then "" else tostring end;
  (.context_window // {}) as $ctx | ($ctx.current_usage // {}) as $usage |
  @sh "cwd=\(.workspace.current_dir // .cwd | text)",
  @sh "model_name=\(.model.display_name | text)",
  @sh "model_id=\(.model.id | text)",
  @sh "effort=\(.effort.level | text)",
  @sh "fast_mode=\(.fast_mode | text)",
  @sh "thinking=\(.thinking.enabled | text)",
  @sh "vim_mode=\(.vim.mode | text)",
  @sh "output_style=\(.output_style.name | text)",
  @sh "agent_name=\(.agent.name | text)",
  @sh "worktree_name=\(.worktree.name | text)",
  @sh "worktree_branch=\(.worktree.branch | text)",
  @sh "worktree_origin=\(.worktree.original_cwd | text)",
  @sh "pr_number=\(.pr.number | text)",
  @sh "pr_review=\(.pr.review_state | text)",
  @sh "model_window=\($ctx.context_window_size | text)",
  @sh "context_pct=\($ctx.used_percentage | text)",
  @sh "context_tokens=\(($usage.input_tokens // 0) + ($usage.cache_read_input_tokens // 0) + ($usage.cache_creation_input_tokens // 0))",
  @sh "cached_tokens=\($usage.cache_read_input_tokens // 0)",
  @sh "session_ms=\(.cost.total_duration_ms // 0)",
  @sh "five_hour_pct=\(.rate_limits.five_hour.used_percentage | text)",
  @sh "five_hour_reset=\(.rate_limits.five_hour.resets_at | text)",
  @sh "week_pct=\(.rate_limits.seven_day.used_percentage | text)",
  @sh "week_reset=\(.rate_limits.seven_day.resets_at | text)"
' 2>/dev/null)"

# Windows paths: basename and cd need forward slashes.
case "$cwd" in [A-Za-z]:[\\/]*) cwd=${cwd//\\//} ;; esac
case "$worktree_origin" in [A-Za-z]:[\\/]*) worktree_origin=${worktree_origin//\\//} ;; esac

# --- Colours ---------------------------------------------------------------
esc=$'\033'
red="${esc}[31m" green="${esc}[32m" yellow="${esc}[33m" blue="${esc}[34m"
magenta="${esc}[35m" cyan="${esc}[36m"
bold="${esc}[1m" dim="${esc}[2m" reset="${esc}[0m"

# --- Terminal width --------------------------------------------------------
# 0 means unknown (no tty): render in full and let the host cut.
cols=0
if [ -n "${COLUMNS:-}" ] && [ "$COLUMNS" -gt 0 ] 2>/dev/null; then
  cols=$COLUMNS
elif size=$(stty size 2>/dev/null </dev/tty); then
  cols=${size#* }
fi

place_max=28 branch_max=60 bar_width=16 gap="   " narrow=
if [ "$cols" -gt 0 ] && [ "$cols" -lt 100 ]; then
  place_max=10 branch_max=24 bar_width=6 gap="  " narrow=1
elif [ "$cols" -gt 0 ] && [ "$cols" -lt 140 ]; then
  place_max=14 branch_max=40 bar_width=10
fi

# --- Helpers ---------------------------------------------------------------
# Whole part of a number, or 0 for anything else.
int() { local n=${1%%.*}; [ -n "$n" ] && [ "$n" -eq "$n" ] 2>/dev/null && echo "$n" || echo 0; }

# 46038 -> 46k, 1000000 -> 1M
short_count() {
  if [ "$1" -ge 1000000 ]; then echo "$(( $1 / 1000000 ))M"
  elif [ "$1" -ge 1000 ]; then echo "$(( $1 / 1000 ))k"
  else echo "$1"; fi
}

# 400k -> 400000, 1M -> 1000000; "auto" and other words -> 0
token_count() {
  case "$1" in
    *[kK]) echo $(( $(int "${1%?}") * 1000 )) ;;
    *[mM]) echo $(( $(int "${1%?}") * 1000000 )) ;;
    *) int "$1" ;;
  esac
}

# 5400 -> 1h30m, 540 -> 9m
duration() {
  if [ "$1" -ge 3600 ]; then printf '%dh%02dm' $(( $1 / 3600 )) $(( $1 % 3600 / 60 ))
  else printf '%dm' $(( $1 / 60 )); fi
}

# clock <epoch> <strftime format>: BSD date first, then GNU
clock() { date -r "$1" "+$2" 2>/dev/null || date -d "@$1" "+$2" 2>/dev/null; }

# shorten <text> <max>
shorten() {
  local head
  if [ "${#1}" -le "$2" ]; then printf '%s' "$1"; return; fi
  head=${1:0:$(( $2 - 1 ))}
  printf '%s…' "${head%"${head##*[![:space:]]}"}"
}

# "fix/a-b", "fix+a-b" and "worktree-fix-a-b" all become "fix-a-b".
slug() { local s; s=$(printf '%s' "$1" | tr 'A-Z/+_.' 'a-z----'); printf '%s' "${s#worktree-}"; }

# Same colours the /effort slider uses for "max".
rainbow() {
  local ramp=(31 91 33 32 36 34 35) i
  for (( i = 0; i < ${#1}; i++ )); do printf '%s' "${esc}[1;${ramp[i % 7]}m${1:i:1}"; done
  printf '%s' "$reset"
}

# --- Cache -----------------------------------------------------------------
cache_path() { printf '%s/%s-%s' "$cache_dir" "$1" "$(printf '%s' "$2" | cksum | tr ' ' '-')"; }

# GNU stat first: there, `stat -f` can succeed with unrelated output.
mtime() { stat -c %Y "$1" 2>/dev/null || stat -f %m "$1" 2>/dev/null || echo 0; }

# fresh <file> <max age in seconds>
fresh() { [ -f "$1" ] && [ $(( now - $(mtime "$1") )) -lt "$2" ]; }

# refresh_in_background <file> <function>: the function writes the file.
# mkdir makes an atomic lock; one older than 60s was left by a crash.
# Never call this inside $( ), which would wait for the job.
refresh_in_background() {
  local lock="$1.lock"
  if [ -d "$lock" ] && [ $(( now - $(mtime "$lock") )) -gt 60 ]; then rmdir "$lock" 2>/dev/null; fi
  mkdir "$lock" 2>/dev/null || return 0
  ( "$2" "$1"; rmdir "$lock" ) </dev/null >/dev/null 2>&1 &
  disown
}

run_timeout() {
  local secs=$1; shift
  if command -v timeout >/dev/null 2>&1; then timeout "$secs" "$@"
  elif command -v perl >/dev/null 2>&1; then perl -e 'alarm shift; exec @ARGV' "$secs" "$@"
  else "$@"; fi
}

# --- Segments --------------------------------------------------------------
seg_row=() seg_priority=() seg_col=() seg_text=()

# add <row> <priority> <column> <text>: priority 1 is kept longest
add() { seg_row+=("$1"); seg_priority+=("$2"); seg_col+=("$3"); seg_text+=("$4"); }

# --- Row 1: where am I -----------------------------------------------------
# Sets repo_root, git_head, git_oid, git_ahead, git_behind and git_dirty.
read_git() {
  repo_root='' git_head='' git_oid='' git_ahead=0 git_behind=0 git_dirty=0
  command -v git >/dev/null 2>&1 || return
  local status
  repo_root=$(git --no-optional-locks -C "$cwd" rev-parse --show-toplevel 2>/dev/null)
  status=$(git --no-optional-locks -C "$cwd" status --porcelain=v2 --branch 2>/dev/null)
  [ -n "$status" ] || return
  read -r git_head git_oid git_ahead git_behind git_dirty <<< "$(printf '%s\n' "$status" | awk '
    /^# branch.head/ {head = $3}
    /^# branch.oid/  {oid = $3}
    /^# branch.ab/   {ahead = substr($3, 2); behind = substr($4, 2)}
    !/^#/            {dirty++}
    END {printf "%s %s %d %d %d", head, oid, ahead, behind, dirty}')"
}

default_branch() {
  local name
  name=$(git -C "$cwd" symbolic-ref --short refs/remotes/origin/HEAD 2>/dev/null)
  if [ -n "$name" ]; then echo "${name#origin/}"; return; fi
  for name in main master; do
    git -C "$cwd" show-ref --verify --quiet "refs/heads/$name" 2>/dev/null && { echo "$name"; return; }
  done
}

# In a worktree, show the repo it came from: its own directory is named after
# the branch.
show_place() {
  local place
  place=$(basename "${worktree_origin:-$cwd}")
  [ -n "$place" ] && add 1 1 1 "$(shorten "$place" "$place_max")"
}

# Sets branch and detached, which show_pr also needs.
show_branch() {
  local shown label prefix='' extra_name=''
  branch=${worktree_branch:-$git_head} detached=
  if [ "$branch" = "(detached)" ]; then branch="@${git_oid:0:7}"; detached=1; fi
  [ -n "$branch" ] || return

  shown=$branch
  if [ -n "$worktree_branch" ]; then
    prefix="wt:"
    shown=${branch#worktree-}
    if [ -n "$worktree_name" ]; then
      if [ "$(slug "$worktree_name")" = "$(slug "$branch")" ]; then shown=$worktree_name
      else extra_name=$worktree_name; fi
    fi
  fi

  label="${prefix}$(shorten "$shown" "$branch_max")"
  if [ -z "$detached" ] && [ -n "$repo_root" ] && [ "$branch" = "$(default_branch)" ]; then
    label="${bold}${red}${label} ⚠${reset}"
  fi
  [ -n "$extra_name" ] && label="${label}${dim}@$(shorten "$extra_name" 16)${reset}"
  [ "$git_dirty" -gt 0 ] && label="${label} ${yellow}●${git_dirty}${reset}"
  [ "$git_ahead" -gt 0 ] && label="${label} ${dim}⇡${git_ahead}${reset}"
  [ "$git_behind" -gt 0 ] && label="${label} ${dim}⇣${git_behind}${reset}"
  add 1 1 2 "$label"
}

# Writes "<number> <state> <is draft> <review or -> <checks>", or an empty file
# when the branch has no PR.
fetch_pr() {
  local tmp="$1.$$"
  (cd "$cwd" 2>/dev/null && run_timeout 8 gh pr view --json number,state,isDraft,reviewDecision,statusCheckRollup 2>/dev/null) \
    | jq -r '
      ([.statusCheckRollup[]?
        | ((.conclusion // .state // "") | ascii_upcase) as $result
        | ((.status // "") | ascii_upcase) as $status
        | if ($result | IN("FAILURE","ERROR","TIMED_OUT","CANCELLED","ACTION_REQUIRED","STARTUP_FAILURE")) then "fail"
          elif ($result | IN("","PENDING","EXPECTED")) or ($status | IN("IN_PROGRESS","QUEUED","PENDING","WAITING","REQUESTED")) then "pending"
          else "ok" end]) as $checks
      | [.number, .state, .isDraft,
         (if (.reviewDecision // "") == "" then "-" else .reviewDecision end),
         (if $checks == [] then "none" else first(("fail", "pending", "ok") | select(IN($checks[]))) end)]
      | map(tostring) | join(" ")' > "$tmp" 2>/dev/null || : > "$tmp"
  mv "$tmp" "$1"
}

# The cached gh result wins over the payload, which has no state or checks.
show_pr() {
  local file number state=OPEN draft review checks=
  if [ -n "$repo_root" ] && [ -n "$branch" ] && [ -z "$detached" ] && command -v gh >/dev/null 2>&1; then
    file=$(cache_path pr "$repo_root|$branch")
    fresh "$file" 60 || refresh_in_background "$file" fetch_pr
    if [ -f "$file" ]; then
      read -r number state draft review checks < "$file"
      pr_number=$number
      case "$draft $review" in
        true*)               pr_review=draft ;;
        *APPROVED)           pr_review=approved ;;
        *CHANGES_REQUESTED)  pr_review=changes_requested ;;
        *)                   pr_review= ;;
      esac
    fi
  fi
  [ -n "$pr_number" ] || return

  case "$state" in
    MERGED) add 1 2 3 "${yellow}#${pr_number} merged → new branch${reset}"; return ;;
    CLOSED) add 1 2 3 "${dim}#${pr_number} closed${reset}"; return ;;
  esac
  case "$pr_review" in
    approved)          add 1 2 3 "#${pr_number} approved" ;;
    changes_requested) add 1 2 3 "#${pr_number} ${red}changes requested${reset}" ;;
    draft)             add 1 2 3 "#${pr_number} ${dim}draft${reset}" ;;
    *)                 add 1 2 3 "#${pr_number}" ;;
  esac
  case "$checks" in
    fail)    add 1 2 3 "${red}checks ✗${reset}" ;;
    pend*)   add 1 2 3 "${yellow}checks ◷${reset}" ;;
    ok)      add 1 2 3 "${dim}checks${reset} ${green}✔${reset}" ;;
  esac
}

# Writes the ports that processes running inside $ports_root listen on,
# leaving out Claude itself.
fetch_ports() {
  local tmp="$1.$$" pids
  lsof -nP -iTCP -sTCP:LISTEN -Fpn 2>/dev/null \
    | awk '/^p/ {pid = substr($0, 2)} /^n/ {sub(/.*:/, ""); print pid, $0}' > "$tmp.listening"
  pids=$(awk '{print $1}' "$tmp.listening" | sort -u | paste -sd, -)
  : > "$tmp"
  if [ -n "$pids" ]; then
    lsof -a -d cwd -p "$pids" -Fpn 2>/dev/null \
      | awk -v root="$ports_root" '
          /^p/ {pid = substr($0, 2)}
          /^n/ {dir = substr($0, 2); if (dir == root || index(dir, root "/") == 1) print pid}' > "$tmp.inside"
    ps -o pid=,comm= -p "$pids" 2>/dev/null | awk '$2 ~ /(^|\/)claude$/ {print $1}' > "$tmp.claude"
    awk '
      FILENAME == ARGV[1] {skip[$1] = 1; next}
      FILENAME == ARGV[2] {if (!skip[$1]) keep[$1] = 1; next}
      keep[$1] {print $2}' "$tmp.claude" "$tmp.inside" "$tmp.listening" | sort -un | paste -sd' ' - > "$tmp"
  fi
  rm -f "$tmp.listening" "$tmp.inside" "$tmp.claude"
  mv "$tmp" "$1"
}

show_ports() {
  local file ports
  ports_root=${repo_root:-$cwd}
  [ -n "$ports_root" ] && command -v lsof >/dev/null 2>&1 || return
  file=$(cache_path ports "$ports_root")
  fresh "$file" 10 || refresh_in_background "$file" fetch_ports
  [ -s "$file" ] || return
  read -r ports < "$file"
  [ -n "$ports" ] && add 1 2 3 "${dim}:${ports// / :}${reset}"
}

show_modes() {
  [ -n "$agent_name" ] && add 1 2 3 "${dim}agent:${agent_name}${reset}"
  [ -n "$output_style" ] && [ "$output_style" != default ] && add 1 3 3 "${dim}${output_style}${reset}"
  case "$vim_mode" in
    "") ;;
    NORMAL) add 1 1 3 "${bold}${yellow}NORMAL${reset}" ;;
    *) add 1 1 3 "${bold}${cyan}INSERT${reset}" ;;
  esac
}

# --- Row 2: model and context ----------------------------------------------
show_model() {
  local label=$model_name level=
  [ -n "$model_name" ] || return
  case "$effort" in low|medium|high|xhigh|max) level=$effort ;; esac
  if [ -n "$narrow" ]; then
    case "$level" in low) level=lo ;; medium) level=md ;; high) level=hi ;; xhigh) level=xh ;; esac
  fi
  if [ "$level" = max ]; then label="${label} $(rainbow max)"
  elif [ -n "$level" ]; then label="${label} ${dim}${level}${reset}"; fi
  [ "$fast_mode" = true ] && label="${label} ${yellow}⚡${reset}"
  [ "$thinking" = false ] && label="${label} ${dim}nothink${reset}"
  add 2 1 1 "$label"
}

# The auto-compact window saved in settings: per model first, then for all.
# Model keys may leave out a [1m] suffix or a date.
saved_compact_window() {
  jq -r --arg id "$model_id" '
    ($id | sub("\\[.*"; "")) as $name | ($name | sub("-[0-9]{8}$"; "")) as $undated
    | [(.modelSettings // {})[$id, $name, $undated].autoCompactWindow, .autoCompactWindow]
    | map(values) | first // ""
  ' "$config_dir/settings.json" 2>/dev/null
}

# matches_payload <window>: does it give the payload's used_percentage, within
# rounding? With no usable percentage yet, any window matches.
matches_payload() {
  local used diff
  used=$(int "$context_pct")
  [ "$used" -gt 0 ] && [ "$used" -lt 100 ] || return 0
  diff=$(( context_tokens * 100 / $1 - used ))
  [ "${diff#-}" -le 1 ]
}

# Prints the window that context use counts against. The payload carries only the
# model's full window, but its used_percentage is of the auto-compact window
# (since 2.1.336). So take the configured window and check it against that.
context_window() {
  local auto_window=400000 # what /autocompact shows for "auto"
  local full window
  full=$(int "$model_window")
  window=$(token_count "${CLAUDE_CODE_AUTO_COMPACT_WINDOW:-}")
  [ "$window" -gt 0 ] || window=$(token_count "$(saved_compact_window)")
  [ "$window" -gt 0 ] || window=$auto_window
  [ "$window" -le "$full" ] || window=$full

  if matches_payload "$window"; then echo "$window"
  elif matches_payload "$full"; then echo "$full" # auto-compact is off
  else echo $(( context_tokens * 100 / $(int "$context_pct") )); fi # set elsewhere: estimate
}

show_context() {
  local window pct color filled usage left
  local full_bar='━━━━━━━━━━━━━━━━' empty_bar='────────────────'
  # In a non-UTF-8 locale these count as bytes.
  [ ${#full_bar} -eq 16 ] || { full_bar='================'; empty_bar='----------------'; }
  [ "$(int "$model_window")" -gt 0 ] || return

  window=$(context_window)
  pct=$(( context_tokens * 100 / window ))
  case "$model_id" in
    *[oO]pus*) color=$magenta ;;
    *[hH]aiku*) color=$blue ;;
    *) color=$green ;;
  esac
  if [ "$pct" -ge 90 ]; then color=$red; elif [ "$pct" -ge 70 ]; then color=$yellow; fi

  usage="$(short_count "$context_tokens")/$(short_count "$window")"
  if [ "$context_tokens" -eq 0 ]; then
    usage="${dim}—/$(short_count "$window")${reset}"
  elif [ "$pct" -ge 70 ]; then
    left=$(( window > context_tokens ? window - context_tokens : 0 ))
    usage="${color}${usage}${reset} ${color}$(short_count "$left") left${reset}"
  fi

  filled=$(( pct * bar_width / 100 ))
  [ "$filled" -gt "$bar_width" ] && filled=$bar_width
  add 2 1 2 "${color}${full_bar:0:filled}${reset}${dim}${empty_bar:0:bar_width - filled}${reset} ${usage}"
}

# How much of the last request came from the prompt cache.
show_cache_hits() {
  local pct color=
  [ "$context_tokens" -gt 0 ] || return
  pct=$(( cached_tokens * 100 / context_tokens ))
  if [ "$pct" -lt 40 ]; then color=$red; elif [ "$pct" -lt 80 ]; then color=$yellow; fi
  add 2 2 3 "${dim}cache${reset} ${color}${pct}%${reset}"
}

show_session_time() {
  local ms; ms=$(int "$session_ms")
  [ "$ms" -gt 0 ] && add 2 3 3 "${dim}$(duration $(( ms / 1000 )))${reset}"
}

# Warns when the always-loaded instruction files are too large.
show_instruction_size() {
  local limit=150000 root=${repo_root:-$cwd} file chars
  [ -n "$root" ] || return
  file=$(cache_path instr "$config_dir|$root")
  if ! fresh "$file" 60; then
    {
      cat "$config_dir/CLAUDE.md" "$root/CLAUDE.md" "$root/CLAUDE.local.md" "$root/AGENTS.md" 2>/dev/null
      [ -d "$root/.claude/rules" ] && find "$root/.claude/rules" -name '*.md' -type f -exec cat {} + 2>/dev/null
    } | wc -m | tr -d ' ' > "$file.$$" && mv "$file.$$" "$file"
  fi
  chars=$(int "$(cat "$file" 2>/dev/null)")
  [ "$chars" -gt "$limit" ] && add 2 1 3 "${red}instr $(( chars / 1000 ))k/$(( limit / 1000 ))k${reset}"
}

# --- Rows 3 and 4: rate limits ---------------------------------------------
# rate_gauge <used %> <tick position or -1> <colour>
# The tick marks how far through the limit's time window we are.
rate_gauge() {
  local filled=$(( ($1 * bar_width + 50) / 100 )) tick=$2 color=$3 i
  local full='━' empty='─' mark='│'
  [ ${#full} -eq 1 ] || { full='='; empty='-'; mark='|'; }
  for (( i = 0; i < bar_width; i++ )); do
    if [ "$i" -eq "$tick" ]; then printf '%s' "${dim}${mark}${reset}"
    elif [ "$i" -lt "$filled" ]; then printf '%s' "${color}${full}${color:+$reset}"
    else printf '%s' "${dim}${empty}${reset}"; fi
  done
}

# rate_clock <five_hour|week> <epoch>
rate_clock() {
  local t
  if [ "$1" = week ]; then t=$(clock "$2" '%a %l:%M %p'); printf '%s' "${t/  / }"
  else t=$(clock "$2" '%l:%M %p'); printf '%s' "${t# }"; fi
}

# show_rate_limit <five_hour|week> <used %> <resets at>
#
# Projects when the limit runs out at the current pace. Yellow: before the
# reset. Red: well before it (red_gap), before it with 90% used, or already out.
show_rate_limit() {
  local kind=$1 used reset_at=0 row label length min_elapsed red_gap
  local started=0 elapsed=-1 left=0 tick=-1 color= on_pace= runs_out= when
  [ -n "$2" ] || return
  used=$(int "$(printf '%.0f' "$2" 2>/dev/null)")
  reset_at=$(int "$3")
  # min_elapsed: too early in the window to project anything.
  if [ "$kind" = week ]; then row=4 label="week" length=604800 min_elapsed=43200 red_gap=86400
  else row=3 label="5-hour" length=18000 min_elapsed=1800 red_gap=1800; fi

  if [ "$reset_at" -gt "$now" ]; then
    started=$(( reset_at - length ))
    left=$(( reset_at - now ))
    elapsed=$(( now > started ? now - started : 0 ))
    tick=$(( (elapsed * bar_width * 2 + length) / (2 * length) ))
    [ "$tick" -ge "$bar_width" ] && tick=$(( bar_width - 1 ))
  fi

  if [ "$used" -ge 100 ]; then
    color=$red
  elif [ "$used" -gt 0 ] && [ "$elapsed" -ge "$min_elapsed" ]; then
    runs_out=$(( started + elapsed * 100 / used ))
    if [ "$runs_out" -ge "$reset_at" ]; then runs_out= on_pace=1
    elif [ $(( reset_at - runs_out )) -ge "$red_gap" ] || [ "$used" -ge 90 ]; then color=$red
    else color=$yellow; fi
  fi

  add "$row" 1 1 "${dim}${label}${reset}"
  add "$row" 1 2 "$(rate_gauge "$used" "$tick" "$color") ${color}${used}%${color:+$reset}"

  if [ -n "$runs_out" ]; then
    add "$row" 1 3 "${color}out ~$(rate_clock "$kind" "$runs_out")${reset}"
  elif [ "$kind" = week ] && [ -n "$on_pace" ] && [ -z "$narrow" ]; then
    # What is left, spread over the remaining days, rounded.
    add "$row" 1 3 "${dim}$(( ((100 - used) * 86400 * 2 + left) / (2 * left) ))%/day${reset}"
  fi

  [ "$left" -gt 0 ] || return
  if [ "$kind" = week ]; then when=$(rate_clock week "$reset_at"); else when=$(duration "$left"); fi
  if [ -n "$narrow" ]; then when="↻${when}"
  elif [ "$kind" = week ]; then when="resets ${when}"
  else when="resets in ${when}"; fi
  if [ "$used" -ge 100 ]; then color=$red; else color=$dim; fi
  add "$row" 1 3 "${color}${when}${reset}"
}

# --- Layout ----------------------------------------------------------------
# These return through a variable: they run often, and $( ) would fork.

# Sets WIDTH to the visible width of <text>, ignoring colour codes.
measure() {
  local rest=$1 plain=
  while [[ $rest == *"$esc"* ]]; do plain+=${rest%%"$esc"*}; rest=${rest#*"$esc"}; rest=${rest#*m}; done
  plain+=$rest
  WIDTH=${#plain}
}

# join_segments <row> <column or any> <max priority>: sets JOINED
join_segments() {
  local i
  JOINED=
  for i in "${!seg_text[@]}"; do
    [ "${seg_row[i]}" = "$1" ] || continue
    [ "$2" = any ] || [ "${seg_col[i]}" = "$2" ] || continue
    [ "${seg_priority[i]}" -le "$3" ] || continue
    JOINED="${JOINED:+$JOINED$gap}${seg_text[i]}"
  done
}

# fits <width>: leaves the host a small margin
fits() { [ "$cols" -le 20 ] || [ "$1" -le $(( cols - 2 )) ]; }

# layout_aligned <max priority>: sets ROWS with columns lined up across rows.
# Fails when the result is too wide.
layout_aligned() {
  local row col line total=0 pad cells=() cell_widths=() col_widths=(0 0 0 0)
  for col in 1 2 3; do
    for row in 1 2 3 4; do
      join_segments "$row" "$col" "$1"; measure "$JOINED"
      cells[row * 4 + col]=$JOINED
      cell_widths[row * 4 + col]=$WIDTH
      [ "$WIDTH" -gt "${col_widths[col]}" ] && col_widths[col]=$WIDTH
    done
    # A column that is empty in every row takes no space.
    [ "${col_widths[col]}" -gt 0 ] && total=$(( total + (total > 0 ? ${#gap} : 0) + col_widths[col] ))
  done
  fits "$total" || return 1

  for row in 1 2 3 4; do
    line=
    for col in 1 2 3; do
      [ "${col_widths[col]}" -gt 0 ] || continue
      printf -v pad '%*s' $(( col_widths[col] - cell_widths[row * 4 + col] )) ''
      line="${line}${cells[row * 4 + col]}${pad}${gap}"
    done
    ROWS[row]=${line%"${line##*[![:space:]]}"}
  done
}

# Sets ROWS without alignment; each row drops only what it must.
layout_packed() {
  local row max
  for row in 1 2 3 4; do
    for max in 3 2 1; do
      join_segments "$row" any "$max"; measure "$JOINED"
      fits "$WIDTH" && break
    done
    ROWS[row]=$JOINED
  done
}

# --- Main ------------------------------------------------------------------
read_git
show_place
show_branch
show_pr
show_ports
show_modes

show_model
show_context
show_cache_hits
show_session_time
show_instruction_size

show_rate_limit five_hour "$five_hour_pct" "$five_hour_reset"
show_rate_limit week "$week_pct" "$week_reset"

ROWS=()
layout_aligned 3 || layout_aligned 2 || layout_aligned 1 || layout_packed

output=
for line in "${ROWS[@]}"; do
  [ -n "$line" ] && output="${output:+$output$'\n'}$line"
done
printf '%s' "$output"
