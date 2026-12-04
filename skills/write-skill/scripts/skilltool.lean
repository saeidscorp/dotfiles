/-
skilltool: lint Agent Skills and compare runs with and without a skill.
Core Lean 4 only: no imports, no Lake. Run with elan's `lean`:

  lean --run skilltool.lean check <skills-dir | skill-dir>...
  lean --run skilltool.lean ab <results.tsv>

check  agentskills.io rules (errors) plus size and style budgets (warnings).
ab     rows `task, arm, pass[, cost]`, tab- or comma-separated, one per run.
       The arm named `base` (or baseline, none, control) is the baseline.
Exit code: 0 ok, 1 errors, 2 usage.
-/

namespace SkillTool

def wordBudget : Nat := 500   -- house budget for a SKILL.md body
def lineLimit : Nat := 500    -- agentskills.io: keep SKILL.md under 500 lines
def tokenLimit : Nat := 5000  -- agentskills.io: body under ~5000 tokens
def specKeys : List String :=
  ["name", "description", "license", "compatibility", "metadata", "allowed-tools"]

/-! Text helpers on `List Char`, independent of the evolving `String` API. -/

def ofChars (cs : List Char) : String := cs.foldl String.push ""

def isWs (c : Char) : Bool := c == ' ' || c == '\t' || c == '\r' || c == '\n'

def trimChars (cs : List Char) : List Char :=
  ((cs.dropWhile isWs).reverse.dropWhile isWs).reverse

def strTrim (s : String) : String := ofChars (trimChars s.toList)

def lower (s : String) : String := ofChars (s.toList.map Char.toLower)

def splitChars (sep : Char) (cs : List Char) : List (List Char) :=
  let step := fun (st : List Char × List (List Char)) (c : Char) =>
    if c == sep then (([] : List Char), st.1.reverse :: st.2) else (c :: st.1, st.2)
  let st := cs.foldl step ([], [])
  (st.1.reverse :: st.2).reverse

def strLines (s : String) : List String :=
  let ls := (splitChars '\n' s.toList).map (fun l => ofChars (l.filter (· != '\r')))
  if s.toList.getLast? == some '\n' then ls.dropLast else ls

def strJoin (sep : String) : List String → String
  | [] => ""
  | [x] => x
  | x :: xs => x ++ sep ++ strJoin sep xs

def hasInfix (p : List Char) : List Char → Bool
  | [] => p.isEmpty
  | c :: rest => p.isPrefixOf (c :: rest) || hasInfix p rest

def contains (s p : String) : Bool := hasInfix p.toList s.toList
def startsWith (s p : String) : Bool := p.toList.isPrefixOf s.toList
def endsWith (s p : String) : Bool := p.toList.reverse.isPrefixOf s.toList.reverse

def wordCount (cs : List Char) : Nat :=
  (cs.foldl (fun (st : Bool × Nat) c =>
    if isWs c then (false, st.2) else if st.1 then st else (true, st.2 + 1)) (false, 0)).2

def padRight (s : String) (n : Nat) : String := s ++ ofChars (List.replicate (n - s.length) ' ')
def padLeft (s : String) (n : Nat) : String := ofChars (List.replicate (n - s.length) ' ') ++ s

def dedup (xs : List String) : List String :=
  xs.foldl (fun acc x => if acc.contains x then acc else acc ++ [x]) []

def insertSorted (x : String) : List String → List String
  | [] => [x]
  | y :: ys => if x < y then x :: y :: ys else y :: insertSorted x ys

def sortStrings (xs : List String) : List String := xs.foldl (fun acc x => insertSorted x acc) []

def lastComponent (p : String) : String :=
  let cs := (p.toList.reverse.dropWhile (· == '/')).reverse
  ofChars ((cs.reverse.takeWhile (· != '/')).reverse)

/-! Frontmatter: the small YAML subset skills use (scalars, quoted, `>`/`|` blocks, maps). -/

structure Field where
  key : String
  value : String
  isMap : Bool

def isIndented (l : String) : Bool :=
  match l.toList with
  | c :: _ => c == ' ' || c == '\t'
  | [] => false

def stripQuotes (s : String) : String :=
  let cs := s.toList
  let n := cs.length
  if n < 2 then s
  else if (cs.head? == some '"' && cs.getLast? == some '"') ||
          (cs.head? == some '\'' && cs.getLast? == some '\'') then
    ofChars ((cs.drop 1).take (n - 2))
  else s

/-- Pair each top-level `key:` line with its indented continuation lines. -/
def groupEntries (ls : List String) : List (String × List String) :=
  let attach := fun (acc : List (String × List String)) (l : String) =>
    match acc with
    | (h, cont) :: rest => (h, l :: cont) :: rest
    | [] => acc
  let step := fun (acc : List (String × List String)) (l : String) =>
    if isIndented l || (strTrim l).isEmpty then attach acc l
    else if (strTrim l).toList.head? == some '#' then acc
    else (l, []) :: acc
  (ls.foldl step []).reverse.map fun e => (e.1, e.2.reverse)

def looksLikeMap (cont : List String) : Bool :=
  !cont.isEmpty && cont.all fun l =>
    let cs := (strTrim l).toList
    hasInfix [':', ' '] cs || cs.getLast? == some ':'

def toField (e : String × List String) : Option Field :=
  let hs := e.1.toList
  match hs.dropWhile (· != ':') with
  | [] => none
  | _ :: v =>
    let key := ofChars (trimChars (hs.takeWhile (· != ':')))
    let v := ofChars (trimChars v)
    let cont := (e.2.map strTrim).filter fun s => !s.isEmpty
    if v.isEmpty then
      if looksLikeMap cont then some (Field.mk key "" true)
      else some (Field.mk key (strJoin " " cont) false)
    else if v.toList.head? == some '>' then some (Field.mk key (strJoin " " cont) false)
    else if v.toList.head? == some '|' then some (Field.mk key (strJoin "\n" cont) false)
    else some (Field.mk key (stripQuotes (strJoin " " (v :: cont))) false)

def nameErrors (n : String) : List String :=
  let cs := n.toList
  (if cs.length = 0 ∨ cs.length > 64 then ["name must be 1-64 characters"] else []) ++
  (if cs.any (fun c => !(c.isLower || c.isDigit || c == '-'))
    then ["name may use only a-z, 0-9 and '-'"] else []) ++
  (if cs.head? == some '-' || cs.getLast? == some '-'
    then ["name must not start or end with '-'"] else []) ++
  (if hasInfix ['-', '-'] cs then ["name must not contain '--'"] else [])

/-! Local file references: markdown link targets and `scripts/`, `references/`, `assets/` paths. -/

def isPathChar (c : Char) : Bool := c.isAlphanum || c == '.' || c == '_' || c == '-' || c == '/'

partial def linkTargets : List Char → List String
  | [] => []
  | ']' :: '(' :: rest => ofChars (rest.takeWhile (· != ')')) :: linkTargets (rest.dropWhile (· != ')'))
  | _ :: rest => linkTargets rest

def localRefs (body : String) : List String :=
  let cs := body.toList
  let links := (linkTargets cs).filterMap fun t =>
    let t := ofChars ((trimChars t.toList).takeWhile (· != '#'))
    if t.isEmpty || contains t ":" || startsWith t "/" then none else some t
  let toks := (splitChars ' ' (cs.map fun c => if isPathChar c then c else ' ')).map ofChars
  let toks := toks.filter fun t =>
    ["scripts/", "references/", "assets/"].any (startsWith t ·) && !endsWith t "/"
  let toks := toks.map fun t => ofChars ((t.toList.reverse.dropWhile (· == '.')).reverse)
  dedup (links ++ toks)

/-! check -/

structure Report where
  name : String
  words : Nat := 0
  lines : Nat := 0
  descLen : Nat := 0
  bodyChars : Nat := 0
  errors : List String := []
  warns : List String := []

def checkSkill (dir : System.FilePath) (dirName : String) : IO Report := do
  let ls := strLines (← IO.FS.readFile (dir / "SKILL.md"))
  let base : Report := { name := dirName, lines := ls.length }
  match ls with
  | [] => return { base with errors := ["SKILL.md is empty"] }
  | hd :: rest =>
    if strTrim hd != "---" then
      return { base with errors := ["SKILL.md must start with a '---' frontmatter line"] }
    let fm := rest.takeWhile fun l => strTrim l != "---"
    match rest.dropWhile (fun l => strTrim l != "---") with
    | [] => return { base with errors := ["frontmatter is not closed by a '---' line"] }
    | _ :: bodyLines =>
      let body := strJoin "\n" bodyLines
      let fields := (groupEntries fm).filterMap toField
      let get := fun (k : String) => (fields.find? fun f => f.key == k).map (·.value)
      let mut errs : List String := []
      let mut warns : List String := []
      match get "name" with
      | none => errs := errs ++ ["missing required field: name"]
      | some n =>
        errs := errs ++ nameErrors n
        if n != dirName then
          errs := errs ++ [s!"name '{n}' must equal the folder name '{dirName}'"]
        if contains (lower n) "claude" || contains (lower n) "anthropic" then
          warns := warns ++ ["name contains a word some hosts reserve (claude, anthropic)"]
      let desc := (get "description").getD ""
      if desc.isEmpty then
        errs := errs ++ ["missing or empty required field: description"]
      if desc.length > 1024 then
        errs := errs ++ [s!"description is {desc.length} characters (max 1024)"]
      if !contains (lower desc) "use when" then
        warns := warns ++ ["description should name its triggers (\"Use when ...\")"]
      if startsWith (lower desc) "i " || startsWith (lower desc) "you " then
        warns := warns ++ ["write the description in the third person"]
      if contains desc "<" || contains desc ">" then
        warns := warns ++ ["description contains '<' or '>'; some hosts reject XML-like tags"]
      match get "compatibility" with
      | some c =>
        if c.length > 500 then
          errs := errs ++ ["compatibility is over 500 characters"]
      | none => pure ()
      for f in fields do
        if !specKeys.contains f.key then
          warns := warns ++ [s!"field '{f.key}' is not in the Agent Skills spec; strict validators reject it"]
      let words := wordCount body.toList
      if ls.length ≥ lineLimit then
        warns := warns ++ [s!"{ls.length} lines; keep SKILL.md under {lineLimit}"]
      if words > wordBudget then
        warns := warns ++ [s!"body is {words} words; budget is {wordBudget}"]
      if body.length / 4 > tokenLimit then
        warns := warns ++ [s!"body is over ~{tokenLimit} tokens"]
      for r in localRefs body do
        if !(← (dir / r).pathExists) then
          warns := warns ++ [s!"referenced file not found: {r}"]
      return { base with words := words, descLen := desc.length, bodyChars := body.length,
                         errors := errs, warns := warns }

def skillDirs (arg : String) : IO (List (System.FilePath × String)) := do
  let p := System.FilePath.mk arg
  if (← (p / "SKILL.md").pathExists) then
    let real ← IO.FS.realPath p
    let n := lastComponent arg
    return [(p, if n == "." || n == ".." then lastComponent real.toString else n)]
  if !(← p.isDir) then
    IO.eprintln s!"skipping {arg}: no SKILL.md and not a directory"
    return []
  let mut names : List String := []
  for e in (← p.readDir) do
    if (← (e.path / "SKILL.md").pathExists) then
      names := e.fileName :: names
  return (sortStrings names).map fun (n : String) => (p / n, n)

def runCheck (args : List String) : IO UInt32 := do
  let mut reports : List Report := []
  for a in args do
    for (d, n) in (← skillDirs a) do
      reports := reports ++ [← checkSkill d n]
  if reports.isEmpty then
    IO.eprintln "no skills found"
    return 1
  IO.println s!"{padRight "skill" 22}{padLeft "words" 6}{padLeft "lines" 6}{padLeft "desc" 6}  status"
  for r in reports do
    let status := if !r.errors.isEmpty then "ERROR" else if !r.warns.isEmpty then "warn" else "ok"
    IO.println s!"{padRight r.name 22}{padLeft (toString r.words) 6}{padLeft (toString r.lines) 6}{padLeft (toString r.descLen) 6}  {status}"
    for e in r.errors do
      IO.println s!"  error: {e}"
    for w in r.warns do
      IO.println s!"  warn:  {w}"
  let sum := fun (f : Report → Nat) => reports.foldl (fun (acc : Nat) r => acc + f r) 0
  let nErr := sum fun r => r.errors.length
  IO.println s!"{reports.length} skills: {sum (·.words)} body words (~{sum (·.bodyChars) / 4} tokens if all load), {sum (·.descLen)} description chars always loaded"
  IO.println s!"{nErr} errors, {sum fun r => r.warns.length} warnings"
  return (if nErr > 0 then 1 else 0)

/-! ab: paired comparison of a baseline arm and a skill arm. -/

def binom (n k : Nat) : Nat :=
  if k > n then 0 else (List.range k).foldl (fun (acc : Nat) i => acc * (n - i) / (i + 1)) 1

/-- Exact two-sided sign test over tasks that changed. -/
def signTestP (better worse : Nat) : Float :=
  let n := better + worse
  if n == 0 then 1.0 else
    let tail := (List.range (min better worse + 1)).foldl (fun (acc : Nat) i => acc + binom n i) 0
    let p := 2.0 * tail.toFloat / (2 ^ n : Nat).toFloat
    if p > 1.0 then 1.0 else p

/-- Two-sided Fisher exact test on pooled runs: base a pass / b fail, skill c pass / d fail. -/
def fisherP (a b c d : Nat) : Float :=
  let r1 := a + b
  let r2 := c + d
  let c1 := a + c
  let weight := fun (x : Nat) => binom r1 x * binom r2 (c1 - x)
  let obs := weight a
  let lo := if c1 > r2 then c1 - r2 else 0
  let hi := min r1 c1
  let num := (List.range (hi + 1 - lo)).foldl
    (fun (acc : Nat) i => let w := weight (lo + i); if w ≤ obs then acc + w else acc) 0
  let den := binom (r1 + r2) c1
  if den == 0 then 1.0 else num.toFloat / den.toFloat

def parseNum? (s : String) : Option Float :=
  let cs := trimChars s.toList
  let cs := if cs.head? == some '$' then cs.drop 1 else cs
  let neg := cs.head? == some '-'
  let cs := if neg then cs.drop 1 else cs
  let ip := cs.takeWhile Char.isDigit
  let rest := cs.dropWhile Char.isDigit
  let fp : List Char := match rest with
    | '.' :: r => r.takeWhile Char.isDigit
    | _ => []
  let used := ip.length + (if rest.head? == some '.' then fp.length + 1 else 0)
  if (ip.isEmpty && fp.isEmpty) || used != cs.length then none
  else
    let nat := fun (ds : List Char) => ds.foldl (fun (n : Nat) (c : Char) => n * 10 + (c.toNat - '0'.toNat)) 0
    let v := (nat ip).toFloat + (nat fp).toFloat / (10 ^ fp.length : Nat).toFloat
    some (if neg then -v else v)

def parsePass? (s : String) : Option Float :=
  match lower (strTrim s) with
  | "pass" | "true" | "yes" => some 1.0
  | "fail" | "false" | "no" => some 0.0
  | t => parseNum? t

structure Row where
  task : String
  arm : String
  pass : Float
  cost : Option Float

def parseRow (line : String) : Option Row :=
  let cs := line.toList
  let sep := if cs.contains '\t' then '\t' else ','
  match (splitChars sep cs).map (fun c => ofChars (trimChars c)) with
  | t :: a :: p :: rest => (parsePass? p).map fun v => Row.mk t a v (rest.head?.bind parseNum?)
  | _ => none

def mean (xs : List Float) : Float :=
  if xs.isEmpty then 0.0 else xs.foldl (· + ·) 0.0 / xs.length.toFloat

def fmt (x : Float) (d : Nat := 2) : String :=
  let neg : Bool := decide (x < 0.0)
  let scale : Nat := 10 ^ d
  let n := (Float.round ((if neg then -x else x) * scale.toFloat)).toUInt64.toNat
  let fs := toString (n % scale)
  let fs := ofChars (List.replicate (d - fs.length) '0') ++ fs
  (if neg && n != 0 then "-" else "") ++ toString (n / scale) ++ (if d == 0 then "" else "." ++ fs)

def signed (x : Float) : String := (if x ≥ 0.0 then "+" else "") ++ fmt x
def fmtP (p : Float) : String := if p < 0.001 then "<0.001" else fmt p 3

def runAb (file : String) : IO UInt32 := do
  let mut rows : List Row := []
  let mut bad := 0
  for l in strLines (← IO.FS.readFile (System.FilePath.mk file)) do
    let t := strTrim l
    if t.isEmpty || startsWith t "#" then
      continue
    match parseRow t with
    | some r =>
      if lower r.task != "task" then
        rows := rows ++ [r]
    | none =>
      if !startsWith (lower t) "task" then
        bad := bad + 1
  if bad > 0 then
    IO.println s!"ignored {bad} line(s) that are not `task, arm, pass[, cost]`"
  let arms := dedup (rows.map (·.arm))
  if arms.length != 2 then
    IO.eprintln s!"need exactly two arms, found {arms.length}: {strJoin ", " arms}"
    return 1
  let baseNames := ["base", "baseline", "none", "without", "control", "no-skill"]
  let baseArm := (arms.find? fun a => baseNames.contains (lower a)).getD (arms.headD "")
  let skillArm := (arms.filter (· != baseArm)).headD ""
  IO.println s!"{padRight "task" 24}{padLeft baseArm 8}{padLeft skillArm 8}{padLeft "delta" 8}  runs"
  let mut better := 0
  let mut worse := 0
  let mut tied := 0
  let mut included : List String := []
  let mut regress : List String := []
  let mut baseRates : List Float := []
  let mut skillRates : List Float := []
  for t in dedup (rows.map (·.task)) do
    let b := rows.filter fun r => r.task == t && r.arm == baseArm
    let s := rows.filter fun r => r.task == t && r.arm == skillArm
    if b.isEmpty || s.isEmpty then
      IO.println s!"{padRight t 24}  skipped: needs runs in both arms"
      continue
    let rb := mean (b.map (·.pass))
    let rs := mean (s.map (·.pass))
    let d := rs - rb
    if d > 1e-9 then
      better := better + 1
    else if d < -1e-9 then
      worse := worse + 1
      regress := regress ++ [t]
    else
      tied := tied + 1
    included := included ++ [t]
    baseRates := baseRates ++ [rb]
    skillRates := skillRates ++ [rs]
    IO.println s!"{padRight t 24}{padLeft (fmt rb) 8}{padLeft (fmt rs) 8}{padLeft (signed d) 8}  {b.length}/{s.length}"
  let mb := mean baseRates
  let ms := mean skillRates
  IO.println ""
  IO.println s!"mean pass rate over tasks: {baseArm} {fmt mb}, {skillArm} {fmt ms} ({signed (ms - mb)})"
  let pSign := signTestP better worse
  IO.println s!"per-task sign test: {better} better, {worse} worse, {tied} tied; two-sided p = {fmtP pSign}"
  let armRows := fun (arm : String) => rows.filter fun r => r.arm == arm && included.contains r.task
  let mut pPooled : Float := 1.0
  if rows.all (fun r => r.pass == 0.0 || r.pass == 1.0) then
    let a := ((armRows baseArm).filter (·.pass == 1.0)).length
    let c := ((armRows skillArm).filter (·.pass == 1.0)).length
    let nb := (armRows baseArm).length
    let ns := (armRows skillArm).length
    pPooled := fisherP a (nb - a) c (ns - c)
    IO.println s!"pooled runs (Fisher exact): {baseArm} {a}/{nb}, {skillArm} {c}/{ns}; two-sided p = {fmtP pPooled}"
  else
    IO.println "pooled test skipped: pass values are not all 0 or 1"
  let bc := (armRows baseArm).filterMap (·.cost)
  let sc := (armRows skillArm).filterMap (·.cost)
  if !bc.isEmpty && !sc.isEmpty then
    let ratio := if mean bc > 0.0 then fmt (mean sc / mean bc) else "n/a"
    IO.println s!"mean cost per run: {baseArm} {fmt (mean bc) 3}, {skillArm} {fmt (mean sc) 3} ({ratio}x)"
  let verdict :=
    if !regress.isEmpty then s!"regressed on {strJoin ", " regress}; fix or drop the skill"
    else if pSign < 0.05 ∧ better > worse then "helps consistently across tasks"
    else if pPooled < 0.05 ∧ ms > mb then "helps on pooled runs; add tasks to confirm it generalizes"
    else if better > worse then "leans positive but is not significant; add tasks or runs"
    else "no measurable gain; drop the skill unless it is nearly free"
  IO.println s!"verdict: {verdict}"
  return 0

def usage : String :=
  "usage:\n  lean --run skilltool.lean check <skills-dir | skill-dir>...\n  lean --run skilltool.lean ab <results.tsv>"

end SkillTool

def main (args : List String) : IO UInt32 :=
  match args with
  | "check" :: dirs@(_ :: _) => SkillTool.runCheck dirs
  | ["ab", file] => SkillTool.runAb file
  | _ => do
    IO.eprintln SkillTool.usage
    return 2
