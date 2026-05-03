#!/usr/bin/env bash
#
# 1453Ai — skills installer (interactive TUI)
#
# What it does:
#   Walks you through choosing skills from the catalog, target agents (Cursor, Claude
#   Code, Codex, …), install scope (project vs global), and symlink vs copy — then
#   runs the official Skills CLI:  npx skills add …  (see github.com/vercel-labs/skills).
#
# Requirements: bash 4+, Node.js (npx). Edit SKILL_ROWS / AGENT_ROWS at the top to
#               customize the catalog and agent list.
#
# Note: we avoid "pipefail" here — pipelines with `while read` can return non-zero under pipefail and exit the whole script (set -e).
set -eu

# ── ANSI (use $'…' so escapes are real bytes — works with cat/printf, not only echo -e)
readonly R=$'\033[0m' BOLD=$'\033[1m' DIM=$'\033[2m'
readonly CYAN=$'\033[0;36m' GREEN=$'\033[0;32m' YELLOW=$'\033[1;33m' BLUE=$'\033[0;34m'
readonly GRAY=$'\033[0;90m' WHITE=$'\033[0;37m' BG_CYAN=$'\033[46m\033[30m'

# ── Skill catalog: category|display name|source|skill_subname|description ──
# skill_subname: passed as --skill; empty = install whole repo. description: plain text (no | chars).
# Each installed skill is a folder containing SKILL.md (agent instructions the CLI copies or links into your agent).
# Use __LOCAL__ as prefix in source for paths relative to this script (e.g. __LOCAL__/.agents/skills/foo).
# Rows whose expanded path is missing are dropped (so optional / vendored skills do not break the menu).
SKILL_ROWS=(
  "SEO & Content|seo-content-writer|https://github.com/aaron-he-zhu/seo-geo-claude-skills|seo-content-writer|SKILL.md: SEO-focused writing, headings, and snippets for articles and landing pages."
  "SEO & Content|ai-seo|https://github.com/coreyhaines31/marketingskills|ai-seo|SKILL.md: AI search and answer-engine optimization (AEO, LLM citations, visibility)."
  "Mobile Apps|vercel-react-best-practices|https://github.com/vercel-labs/agent-skills|vercel-react-best-practices|SKILL.md: Vercel team React and Next.js performance patterns for apps."
  "Mobile Apps|vercel-react-native-skills|https://github.com/vercel-labs/agent-skills|vercel-react-native-skills|SKILL.md: React Native guidance aligned with Vercel-style best practices."
  "Mobile Apps|building-native-ui|https://skills.sh/expo/skills/building-native-ui||SKILL.md: Expo and native mobile UI structure and implementation notes."
  "UI & UX Design|web-design-guidelines|https://github.com/vercel-labs/agent-skills|web-design-guidelines|SKILL.md: Web design rules and checks for production UIs."
  "UI & UX Design|frontend-design|https://github.com/anthropics/skills|frontend-design|SKILL.md: Anthropic frontend craft—distinctive UI, not generic templates."
  "UI & UX Design|ui-ux-pro-max|https://github.com/nextlevelbuilder/ui-ux-pro-max-skill|ui-ux-pro-max|SKILL.md: Broad UI/UX reference (styles, palettes, fonts, components, stacks)."
  "Brainstorming|superpowers (obra)|obra/superpowers||SKILL.md bundle: brainstorming, planning, TDD, and dev workflow skills from Obra superpowers."
  "Security|ecosystem-security|__LOCAL__/.agents/skills/ecosystem-security||SKILL.md: Three-layer security ecosystem — audit, adaptive-guard, continuous defense."
  "Security|security-orchestrator|__LOCAL__/.agents/skills/security-orchestrator||SKILL.md: Runs security-auditor and adaptive-guard in the right order and manages workflow."
  "Security|security-auditor|__LOCAL__/.agents/skills/security-auditor||SKILL.md: Static skill audit, guard rules, and trust scoring."
  "Security|adaptive-guard|__LOCAL__/.agents/skills/adaptive-guard||SKILL.md: Real-time K0–K4 filtering, ML/LLM judge, adaptive rules."
  "Email|email-best-practices|https://github.com/resend/email-best-practices|email-best-practices|SKILL.md: Email best practices from Resend — templates, subject lines, deliverability, and compliance."
)

# Agents: id|display name|section (universal|additional)|default_selected (0|1)
# CLI slugs should match `npx skills add --agent <slug>`; adjust if your CLI version differs.
AGENT_ROWS=(
  "amp|Amp|universal|1"
  "antigravity|Antigravity|universal|1"
  "cline|Cline|universal|1"
  "codex|Codex|universal|1"
  "cursor|Cursor|universal|1"
  "deep-agents|Deep Agents|universal|1"
  "gemini-cli|Gemini CLI|universal|1"
  "github-copilot|GitHub Copilot|universal|1"
  "kimi-code-cli|Kimi Code CLI|universal|1"
  "opencode|OpenCode|universal|1"
  "warp|Warp|universal|1"
  "claude-code|Claude Code|additional|0"
  "augment|Augment|additional|0"
  "openclaw|OpenClaw|additional|0"
)

# ── Helpers ──────────────────────────────────────────────────────────
clear_screen() { printf '\033[2J\033[H'; }

die() { echo -e "${YELLOW}$*${R}" >&2; exit 1; }

# Large ASCII for "1453Ai" (figlet "banner" font, ~8×41 — used when figlet/npx unavailable).
_print_banner_fallback_art() {
  cat <<'ART'
   #   #       #######  #####     #      
  ##   #    #  #       #     #   # #   # 
 # #   #    #  #             #  #   #  # 
   #   #    #  ######   #####  #     # # 
   #   #######       #       # ####### # 
   #        #  #     # #     # #     # # 
 #####      #   #####   #####  #     # # 
                                         
ART
}

# Banner: 1453Ai — prefer large figlet fonts (banner/block), then npx figlet-cli, then embedded art.
print_banner() {
  echo -e "${CYAN}"
  if command -v figlet &>/dev/null; then
    figlet -f banner "1453Ai" 2>/dev/null \
      || figlet -f block "1453Ai" 2>/dev/null \
      || figlet -f big "1453Ai" 2>/dev/null \
      || figlet -f standard "1453Ai" 2>/dev/null \
      || figlet -f small "1453Ai" 2>/dev/null \
      || { echo -e "${BOLD}${WHITE}"; _print_banner_fallback_art; }
  elif command -v npx &>/dev/null; then
    npx --yes figlet-cli -f banner "1453Ai" 2>/dev/null \
      || { echo -e "${BOLD}${WHITE}"; _print_banner_fallback_art; }
  else
    echo -e "${BOLD}${WHITE}"
    _print_banner_fallback_art
  fi
  echo -e "${R}"
  echo
}

# Shown on the skill-selection screen (that view redraws often; intro in main() alone would flash away).
print_about_script() {
  local n=${#SKILL_ROWS[@]}
  echo -e "${BOLD}${WHITE}About this script${R}"
  echo -e "${DIM}  1453Ai skills installer runs ${CYAN}npx skills add${R}${DIM} so packaged skills (folders with ${WHITE}SKILL.md${DIM}) are installed into the coding agents you pick.${R}"
  echo -e "${DIM}  ${WHITE}Flow:${R} pick a category → select skills in that category (repeat for more) → continue → agents (Codex, Cursor, …) → scope → confirm.${R}"
  echo -e "${DIM}  ${WHITE}Catalog:${R} ${n} skills · CLI docs ${BLUE}https://github.com/vercel-labs/skills${R}"
  echo
}

draw_box_top()    { echo -e "${WHITE}+$(printf -- '-%.0s' {1..58})+${R}"; }
draw_box_mid()    { echo -e "${WHITE}|${R} $* ${WHITE}|${R}"; }
draw_box_bottom() { echo -e "${WHITE}+$(printf -- '-%.0s' {1..58})+${R}"; }

# Wrap description text for the skill list (indent is spaces before DIM text)
print_wrapped_desc() {
  local indent="$1" text="$2"
  [[ -z $text ]] && return 0
  local cols=${COLUMNS:-80}
  local prefix_len=${#indent}
  local w=$((cols - prefix_len - 2))
  if ((w < 36)); then w=36; fi
  local line
  # Process substitution avoids pipefail/subshell pitfalls with `set -e`
  while IFS= read -r line || [[ -n $line ]]; do
    echo -e "${indent}${DIM}${line}${R}"
  done < <(printf '%s\n' "$text" | fold -s -w "$w" 2>/dev/null || printf '%s\n' "$text")
}

# Read arrow / space / enter. Sets global: KEY=up|down|space|enter|esc|char
read_key() {
  local k1 k2 k3
  IFS= read -rsn1 k1 || { KEY=; return; }
  if [[ $k1 == $'\e' ]]; then
    IFS= read -rsn2 k2 || { KEY=esc; return; }
    case $k2 in
      '[A') KEY=up ;;
      '[B') KEY=down ;;
      *) KEY=esc ;;
    esac
  elif [[ $k1 == '' ]]; then
    KEY=enter
  elif [[ $k1 == ' ' ]]; then
    KEY=space
  else
    KEY=char
    KEYCHAR=$k1
  fi
}

# Multi-select: labels[] -> toggles[] (0/1).
# Optional 4th arg: name of parallel descriptions array. Optional 5th: 0 = skip "About" block (category sub-menus).
multiselect_loop() {
  local -n _labels=$1
  local -n _sel=$2
  local _title=$3
  local _has_desc=0
  local _desc_name=${4:-}
  local _show_about=${5:-1}
  if [[ -n $_desc_name ]]; then
    _has_desc=1
    local -n _desc="$_desc_name"
  fi
  local _cursor=0
  local _n=${#_labels[@]}
  local i
  for ((i=0; i<_n; i++)); do [[ -z ${_sel[i]+x} ]] && _sel[i]=0; done
  while true; do
    clear_screen
    print_banner
    if [[ $_has_desc -eq 1 && $_show_about -eq 1 ]]; then
      print_about_script
    fi
    echo -e "${BOLD}${WHITE}${_title}${R}"
    echo
    local _cnt=0
    for ((i=0; i<_n; i++)); do
      local mark="${GRAY}○${R}" prefix=" "
      [[ ${_sel[i]} -eq 1 ]] && { mark="${GREEN}●${R}"; _cnt=$((_cnt + 1)); }
      [[ $i -eq $_cursor ]] && prefix="${CYAN}>${R}"
      echo -e "  $prefix $mark  ${_labels[i]}"
      if [[ $_has_desc -eq 1 ]]; then
        print_wrapped_desc "         " "${_desc[i]:-}"
      fi
    done
    echo
    echo -e "${DIM}Selected: ${_cnt}  ·  ↑↓ move · space toggle · enter confirm${R}"
    read_key
    case ${KEY:-} in
      up)   _cursor=$(( (_cursor + _n - 1) % _n )) ;;
      down) _cursor=$(( (_cursor + 1) % _n )) ;;
      space) [[ ${_sel[_cursor]} -eq 1 ]] && _sel[_cursor]=0 || _sel[_cursor]=1 ;;
      enter) break ;;
      esc)   echo "Aborted."; exit 1 ;;
      *)    : ;; # EOF / unknown key: avoid busy-loop if stdin is not a keyboard
    esac
  done
}

# Expand __LOCAL__ to absolute paths; drop rows if that path is not a directory.
expand_skill_rows_local() {
  local root
  root="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)" || return 0
  local -a _out=()
  local row c n src sub desc
  for row in "${SKILL_ROWS[@]}"; do
    IFS='|' read -r c n src sub desc <<<"$row"
    if [[ $src == __LOCAL__/* ]]; then
      src=${src/__LOCAL__/$root}
      [[ -d $src ]] || continue
    fi
    _out+=("${c}|${n}|${src}|${sub}|${desc}")
  done
  SKILL_ROWS=("${_out[@]}")
}

# Parse SKILL_ROWS -> parallel arrays + category list for display
build_skill_arrays() {
  expand_skill_rows_local
  SKILL_LABELS=()
  SKILL_CAT=()
  SKILL_NAMES=()
  SKILL_SRC=()
  SKILL_SUB=()
  SKILL_DESC=()
  CATEGORY_ORDER=()
  local -A _cat_seen=()
  local row
  for row in "${SKILL_ROWS[@]}"; do
    IFS='|' read -r c n src sub desc <<<"$row"
    SKILL_CAT+=("$c")
    SKILL_NAMES+=("$n")
    SKILL_SRC+=("$src")
    SKILL_SUB+=("$sub")
    SKILL_DESC+=("$desc")
    SKILL_LABELS+=("${DIM}[${c}]${R} ${WHITE}${n}${R}")
    [[ -z ${_cat_seen[$c]+x} ]] && { _cat_seen[$c]=1; CATEGORY_ORDER+=("$c"); }
  done
}

# Count skills in a category (for menu hints)
count_skills_in_category() {
  local want="$1" n=0 i
  for ((i=0; i<${#SKILL_CAT[@]}; i++)); do
    [[ ${SKILL_CAT[$i]} == "$want" ]] && n=$((n + 1))
  done
  echo "$n"
}

# Sum selected skills (pass array name, e.g. SEL_SKILLS)
count_selected_skills() {
  local _sn="$1"
  local -n _s="$_sn"
  local n=0 i
  for i in "${!_s[@]}"; do
    [[ ${_s[i]} -eq 1 ]] && n=$((n + 1))
  done
  echo "$n"
}

# Multi-select for one category; updates SEL_SKILLS at matching indices.
# Args: category name, array name string (e.g. SEL_SKILLS).
multiselect_skills_in_category() {
  local _cat="$1"
  local _sel_name="$2"
  local -n _g_sel="$_sel_name"
  FILTERED_LABELS=()
  FILTERED_DESC=()
  FILTERED_GIDX=()
  local i
  for ((i=0; i<${#SKILL_CAT[@]}; i++)); do
    [[ ${SKILL_CAT[$i]} == "$_cat" ]] || continue
    FILTERED_GIDX+=("$i")
    FILTERED_LABELS+=("${SKILL_LABELS[$i]}")
    FILTERED_DESC+=("${SKILL_DESC[$i]}")
  done
  [[ ${#FILTERED_GIDX[@]} -eq 0 ]] && return 0
  FILTERED_SUBSEL=()
  for i in "${!FILTERED_GIDX[@]}"; do
    FILTERED_SUBSEL[i]=${_g_sel[FILTERED_GIDX[i]]:-0}
  done
  multiselect_loop FILTERED_LABELS FILTERED_SUBSEL "Skills in category: ${_cat}  (enter = save & return to categories)" FILTERED_DESC 0
  for i in "${!FILTERED_GIDX[@]}"; do
    _g_sel[FILTERED_GIDX[i]]=${FILTERED_SUBSEL[i]}
  done
}

# Step 1: pick category → drill into multi-select skills; repeat until Continue.
category_then_skills_loop() {
  local _sel_name="$1"
  local -n _g_sel="$_sel_name"
  local n_skills=${#SKILL_NAMES[@]}
  local i
  for ((i=0; i<n_skills; i++)); do _g_sel[i]=0; done

  local -a _menu=()
  local _cursor=0 _j _total _cont_idx

  while true; do
    _menu=()
    for ((_j=0; _j<${#CATEGORY_ORDER[@]}; _j++)); do
      local cn="${CATEGORY_ORDER[$_j]}"
      local nc
      nc=$(count_skills_in_category "$cn")
      _menu+=("${cn}  ${DIM}(${nc} skills)${R}")
    done
    _menu+=("${GREEN}── Continue → choose agents & install ──${R}")
    _cont_idx=$((${#_menu[@]} - 1))

    clear_screen
    print_banner
    print_about_script
    echo -e "${BOLD}${WHITE}Step 1 — Pick a category${R}"
    echo -e "${DIM}Enter opens that category so you can toggle skills (space). Enter again saves and returns here.${R}"
    echo -e "${DIM}Pick another category to add more. When done, choose ${WHITE}Continue${DIM}.${R}"
    _total=$(count_selected_skills "$_sel_name")
    echo -e "${DIM}Total skills selected: ${WHITE}${_total}${R}"
    echo
    local mi
    for ((mi=0; mi<${#_menu[@]}; mi++)); do
      local p="  "
      [[ $mi -eq $_cursor ]] && p="${CYAN}>${R} "
      echo -e "${p}${_menu[mi]}"
    done
    echo
    echo -e "${DIM}↑↓ move · enter open category or continue${R}"
    read_key
    case ${KEY:-} in
      up)   _cursor=$(( (_cursor + ${#_menu[@]} - 1) % ${#_menu[@]} )) ;;
      down) _cursor=$(( (_cursor + 1) % ${#_menu[@]} )) ;;
      enter)
        if [[ $_cursor -eq $_cont_idx ]]; then
          _total=$(count_selected_skills "$_sel_name")
          if [[ $_total -gt 0 ]]; then
            return 0
          fi
          echo -e "${YELLOW}Select at least one skill inside a category first (open a category above).${R}"
          sleep 1
        else
          multiselect_skills_in_category "${CATEGORY_ORDER[$_cursor]}" "$_sel_name"
        fi
        ;;
      esc) echo "Aborted."; exit 1 ;;
      *)   : ;;
    esac
  done
}

build_agent_arrays() {
  AGENT_IDS=()
  AGENT_LABELS=()
  AGENT_SEC=()
  AGENT_DEF=()
  local row
  for row in "${AGENT_ROWS[@]}"; do
    IFS='|' read -r id name sec def <<<"$row"
    AGENT_IDS+=("$id")
    AGENT_SEC+=("$sec")
    AGENT_DEF+=("$def")
    local tag=""
    [[ $sec == universal ]] && tag="${BG_CYAN} universal ${R} "
    AGENT_LABELS+=("${tag}${name} ${DIM}(${id})${R}")
  done
}

# Yes/No at cursor
confirm_yesno() {
  local prompt="$1"
  local cur=0 choices=("Yes" "No")
  while true; do
    clear_screen
    print_banner
    echo -e "${BOLD}${WHITE}${prompt}${R}"
    echo
    local i
    for i in 0 1; do
      local p="  "
      [[ $i -eq $cur ]] && p="${CYAN}>${R} "
      echo -e "${p}${choices[i]}"
    done
    read_key
    case ${KEY:-} in
      up|left)   cur=0 ;;
      down|right) cur=1 ;;
      enter) [[ $cur -eq 0 ]] && return 0 || return 1 ;;
      esc) exit 1 ;;
      *)   : ;;
    esac
  done
}

# Simple two-option picker (prints 0 or 1 to stdout; UI on stderr)
pick_option() {
  local title="$1" a="$2" b="$3"
  local cur=0 opts=("$a" "$b")
  while true; do
    clear_screen >&2
    print_banner >&2
    echo -e "${BOLD}${WHITE}${title}${R}" >&2
    echo >&2
    local i
    for i in 0 1; do
      local p="  "
      [[ $i -eq $cur ]] && p="${CYAN}>${R} "
      echo -e "${p}${opts[i]}" >&2
    done
    read_key
    case ${KEY:-} in
      up|left)   cur=0 ;;
      down|right) cur=1 ;;
      enter) printf '%s' "$cur"; return ;;
      esc) exit 1 ;;
      *)   : ;;
    esac
  done
}

run_install() {
  local -n _idx=$1
  local scope_global=$2
  local use_copy=$3
  local agent_args=()
  local id
  for id in "${SELECTED_AGENT_IDS[@]}"; do
    agent_args+=(--agent "$id")
  done

  # Group by source
  declare -A skills_by_src=()
  local i src sub
  for i in "${!_idx[@]}"; do
    [[ ${_idx[$i]} -eq 0 ]] && continue
    src="${SKILL_SRC[$i]}"
    sub="${SKILL_SUB[$i]}"
    if [[ -n $sub ]]; then
      skills_by_src[$src]="${skills_by_src[$src]:+${skills_by_src[$src]} }$sub"
    else
      skills_by_src[$src]="__WHOLE__"
    fi
  done

  local gflag=() cflag=()
  [[ $scope_global -eq 1 ]] && gflag=(--global)
  [[ $use_copy -eq 1 ]] && cflag=(--copy)

  for src in "${!skills_by_src[@]}"; do
    local bundle="${skills_by_src[$src]}"
    if [[ $bundle == "__WHOLE__" ]]; then
      echo -e "${CYAN}npx${R} skills add ${GREEN}${src}${R} ${gflag[*]} ${cflag[*]} ${agent_args[*]} -y"
      npx skills add "$src" "${gflag[@]}" "${cflag[@]}" "${agent_args[@]}" -y
    else
      local skill_args=() _parts
      read -r -a _parts <<<"$bundle"
      local s
      for s in "${_parts[@]}"; do
        [[ -n $s ]] && skill_args+=(--skill "$s")
      done
      echo -e "${CYAN}npx${R} skills add ${GREEN}${src}${R} ${skill_args[*]} ${gflag[*]} ${cflag[*]} ${agent_args[*]} -y"
      npx skills add "$src" "${skill_args[@]}" "${gflag[@]}" "${cflag[@]}" "${agent_args[@]}" -y
    fi
  done
}

main() {
  command -v npx >/dev/null 2>&1 || die "npx not found. Install Node.js first."

  # Without a TTY, arrow keys / space do not work and the menu can spin or exit oddly (e.g. PowerShell piping bash).
  if [[ ! -t 0 ]] || [[ ! -t 1 ]]; then
    die $'This installer must run in an interactive terminal.\n\nOpen Git Bash or Windows Terminal, cd to this folder, then:\n  bash ./install-skills.sh\n\nOr run:  install-skills.cmd\n(from File Explorer or cmd.exe in this directory)'
  fi

  build_skill_arrays
  build_agent_arrays

  clear_screen
  print_banner

  # --- Step 1: category → skills (per-category multi-select), then Continue ---
  local -a SEL_SKILLS=()
  category_then_skills_loop SEL_SKILLS
  local selected_count=0
  local i
  for i in "${!SEL_SKILLS[@]}"; do
    [[ ${SEL_SKILLS[$i]} -eq 1 ]] && selected_count=$((selected_count + 1))
  done
  [[ $selected_count -eq 0 ]] && die "No skills selected."

  # --- Agents: init selection from defaults ---
  local -a SEL_AGENTS=()
  for i in "${!AGENT_IDS[@]}"; do
    SEL_AGENTS[i]=${AGENT_DEF[$i]}
  done
  multiselect_loop AGENT_LABELS SEL_AGENTS "Which agents should receive these skills?"
  local -a SELECTED_AGENT_IDS=()
  for i in "${!SEL_AGENTS[@]}"; do
    [[ ${SEL_AGENTS[$i]} -eq 1 ]] && SELECTED_AGENT_IDS+=("${AGENT_IDS[$i]}")
  done
  [[ ${#SELECTED_AGENT_IDS[@]} -eq 0 ]] && die "No agents selected."

  # --- Scope & method ---
  local scope pick
  pick=$(pick_option "Installation scope" "Project (default)" "Global (-g)")
  scope=$pick
  pick=$(pick_option "Installation method" "Symlinks (recommended)" "Copy files (--copy)")
  local copy=0
  [[ $pick -eq 1 ]] && copy=1

  # --- Summary box ---
  clear_screen
  print_banner
  draw_box_top
  echo -e "${WHITE}|${R} ${BOLD}Installation summary${R} ${WHITE}|${R}"
  draw_box_mid "Skills selected: ${selected_count}"
  local names=()
  for i in "${!SEL_SKILLS[@]}"; do
    [[ ${SEL_SKILLS[$i]} -eq 1 ]] || continue
    names+=("${SKILL_NAMES[$i]}")
  done
  local joined
  joined=$(printf '%s, ' "${names[@]}")
  joined=${joined%, }
  draw_box_mid "$joined"
  draw_box_mid "Scope: $([[ $scope -eq 1 ]] && echo Global || echo Project)"
  draw_box_mid "Method: $([[ $copy -eq 1 ]] && echo Copy || echo Symlink)"
  local aglist
  aglist=$(printf '%s, ' "${SELECTED_AGENT_IDS[@]}")
  aglist=${aglist%, }
  draw_box_mid "Agents: ${aglist}"
  draw_box_bottom
  echo
  echo -e "${YELLOW}Security:${R} review third-party skills before use. See ${BLUE}https://github.com/vercel-labs/skills${R}"
  echo

  confirm_yesno "Proceed with installation?" || { echo "Cancelled."; exit 0; }

  echo
  run_install SEL_SKILLS "$scope" "$copy"
  echo
  echo -e "${GREEN}Done.${R}"
}

main "$@"
