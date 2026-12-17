# tools/run_stale.sh: decides which pipeline steps are stale. Sourced by run.sh (and by
# tools/test_run_sh.sh). Needs from the caller: STAMPS, HASHPY, OUT/IN/DEP/FORCE, note, dry.
#
# A step is stale when an output is missing, an input changed, or a step it depends on gave new results.
# Changed means: the content differs. $STAMPS/<step>.hashes holds a fingerprint of every input the step was built from
# (tools/code_hash.py: scripts by their code, so comments and formatting never rebuild; other files by their bytes). File
# times decide nothing, nor does the Python version. Nothing to compare with = stale: it cannot be known to be current.
# After a step ran, tools/what_changed.py says whether the finished maps differ; if not, the steps after it stay current.
# Steps that keep finished tiles compare each tile the same way (tools/made_from.py).
declare -A RAN=() NEWRAW=()   # RAN: steps that gave new results (in a plan: that will run); NEWRAW: step -> raw item about to be downloaded
PROCESSED=${PROCESSED:-data/processed}

mtime_newer() { [[ $1 -nt $2 ]]; }
expand() { local p; for p in $1; do compgen -G "$p" || true; done; }

newest_file() {  # newest regular file below dir $1 (empty if none); no GNU-only find options
  if [[ $(uname -s) == Darwin ]]; then find "$1" -type f -exec stat -f '%m %N' {} + 2>/dev/null
  else find "$1" -type f -exec stat -c '%Y %n' {} + 2>/dev/null; fi | sort -rn | sed -n 1p | cut -d' ' -f2-
}
ref_of() {  # file whose mtime stands for "when step $1 last completed"
  local s=$1 f best="" o
  [[ -f $STAMPS/$s.done ]] && { echo "$STAMPS/$s.done"; return; }
  for o in ${OUT[$s]}; do   # the newest output file marks when the step last finished
    if [[ -d $o ]]; then f=$(newest_file "$o"); else f=$o; fi
    if [[ -e $f ]] && { [[ -z $best ]] || [[ $f -nt $best ]]; }; then best=$f; fi
  done
  echo "$best"
}

# ---- fingerprints of a step's inputs
TAG_NOW=""; TAG_LEGACY=""
tag_now() { [[ -n $TAG_NOW ]] || TAG_NOW=$($HASHPY -I tools/code_hash.py --tag); echo "$TAG_NOW"; }
tag_legacy() { [[ -n $TAG_LEGACY ]] || TAG_LEGACY=$($HASHPY -I tools/code_hash.py --legacy-tag); echo "$TAG_LEGACY"; }
hash_lines() {  # "<hash>  <path>" for every input of step $1
  local files; files=$(expand "${IN[$1]:-}")
  [[ -z $files ]] || $HASHPY -I tools/code_hash.py --cache "$STAMPS/file_hashes.json" $(dry || echo --write) $files
}
legacy_lines() {  # the same as records before 2026-12-17: scripts only, hashed the old way
  local files; files=$(expand "${IN[$1]:-}" | grep '\.py$' || true)
  [[ -z $files ]] || $HASHPY -I tools/code_hash.py --legacy $files
}
record_hashes() {  # remember what a step was built from (call when the step completes)
  mkdir -p "$STAMPS"; { tag_now; hash_lines "$1"; } >"$STAMPS/$1.hashes.part"; mv -f "$STAMPS/$1.hashes.part" "$STAMPS/$1.hashes"
}
differing() {  # prints the first of the lines on stdin that record $1 does not have; nothing when it has them all
  local h p
  while read -r h p; do grep -qxF "$h  $p" "$1" || { echo "$p"; return 0; }; done
  return 0
}
input_changed() {  # prints why the inputs of step $1 are not (known to be) those it was built from
  local s=$1 f=$STAMPS/$1.hashes tag p q
  [[ -n $(expand "${IN[$s]:-}") ]] || return 0
  [[ -f $f ]] || { echo "nothing recorded about what it was built from"; return 0; }
  tag=$(sed -n 1p "$f")
  if [[ $tag == "$(tag_now)" ]]; then
    p=$(differing "$f" < <(hash_lines "$s"))
    [[ -z $p ]] || { echo "$p changed$([[ $p == *.py ]] && echo " (code, not only comments)")"; return 0; }
    while read -r _ q; do [[ -z $q || -e $q ]] || { echo "$q is gone"; return 0; }; done < <(sed 1d "$f")
  elif [[ $tag == "$(tag_legacy)" ]]; then   # an old record by this Python: its scripts can be compared, other files by time
    p=$(differing "$f" < <(legacy_lines "$s"))
    [[ -z $p ]] || { echo "$p changed (code, not only comments)"; return 0; }
    while IFS= read -r p; do
      [[ -z $p || $p == *.py ]] || ! mtime_newer "$p" "$STAMPS/$s.done" || { echo "$p is newer than last build"; return 0; }
    done < <(expand "${IN[$s]:-}")
  elif [[ $tag == "# code "* ]]; then return 0   # another layout of tools/: files only moved (code_hash.py LAYOUT)
  else echo "its record was written by another Python, so what changed cannot be known"; fi
  return 0
}
migrate_hashes() {  # an older record whose step is current: write it again as of now, never rebuild
  local s=$1 f=$STAMPS/$1.hashes
  [[ -f $STAMPS/$s.done && -f $f ]] || return 0
  [[ $(sed -n 1p "$f") == "$(tag_now)" ]] && return 0
  dry && return 0
  [[ -z $(input_changed "$s") ]] || return 0
  record_hashes "$s"; note "recorded what step $s was built from"
}

# ---- did a step give new results?
results_of() { [[ -f $STAMPS/$1.new ]] && echo "$STAMPS/$1.new" || echo "$STAMPS/$1.done"; }  # when its results last changed
watch_results() {  # before the first step that runs: the maps as they are now
  [[ -n ${WATCHING:-} ]] && return 0
  mkdir -p "$STAMPS" "$PROCESSED"; $HASHPY tools/what_changed.py "$PROCESSED" "$STAMPS/results.json" >/dev/null; WATCHING=1
}
step_starts() {  # a step that was cut off may have written files already: then it counts as changed, whatever comes
  mkdir -p "$STAMPS"; CUT_OFF=""; [[ ! -f $STAMPS/$1.running ]] || CUT_OFF=1
  touch "$STAMPS/$1.running"
}
step_ended() {  # stamps step $1; sets RAN[$1] when the maps differ from before
  local s=$1 n first=""
  [[ -f $STAMPS/$s.done ]] || first=1
  read -r n _ < <($HASHPY tools/what_changed.py "$PROCESSED" "$STAMPS/results.json")
  [[ -n $first || -f $STAMPS/$s.new ]] || touch -r "$STAMPS/$s.done" "$STAMPS/$s.new"
  touch "$STAMPS/$s.done"; record_hashes "$s"
  if [[ -n $first || -n $CUT_OFF || $n != 0 ]]; then RAN[$s]=1; touch "$STAMPS/$s.new"; note "(step $s: $n files are new or different)"
  else note "(step $s: everything came out as before, so the steps after it are not affected)"; fi
  rm -f "$STAMPS/$s.running"
}

# ---- staleness
why_run() {  # prints a reason if step $1 must run, nothing if up to date
  local s=$1 o d ref
  [[ -n ${FORCE[$s]:-} ]] && { echo "forced (--force-step)"; return; }
  for o in ${OUT[$s]}; do
    if [[ -d $o ]]; then [[ -n $(ls -A "$o" 2>/dev/null) ]] || { echo "output $o empty"; return; }
    else [[ -e $o ]] || { echo "output $o missing"; return; }; fi
  done
  [[ $s == 06 ]] && return     # committed outputs: only rebuilt when missing
  ref=$(ref_of "$s"); [[ -n $ref ]] || { echo "no output files"; return; }
  [[ -f $STAMPS/$s.running ]] && { echo "it was cut off last time"; return; }
  [[ -n ${NEWRAW[$s]:-} ]] && { echo "new raw data (${NEWRAW[$s]}) will be downloaded"; return; }
  for d in ${DEP[$s]:-}; do
    [[ -n ${RAN[$d]:-} ]] && { [[ -z ${PLANNING:-} ]] && echo "step $d gave new results" || echo "if step $d gives new results"; return; }
    [[ -f $STAMPS/$d.done && -f $STAMPS/$s.done ]] && mtime_newer "$(results_of "$d")" "$STAMPS/$s.done" && { echo "step $d gave new results"; return; }
  done
  input_changed "$s"
  return 0
}
