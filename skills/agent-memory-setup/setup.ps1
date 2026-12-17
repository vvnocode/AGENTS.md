<#
vvnocode/AGENTS.md agent-memory-setup setup.ps1 -- Windows counterpart of setup.sh.
Lets Claude Code / Codex / dsh / opencode / pi share one instruction file (AGENTS.md) and one in-repo memory (.memory/) in a repo.

Usage:  setup.ps1 [RepoPath] [-WithRule]        (the setup.sh spelling --with-rule is accepted as well)
  RepoPath   defaults to the git repository that contains the current directory
  -WithRule  append the "project memory" section to AGENTS.md. Machines carrying a cross-tool global rule set (for example
             the "project memory" section of vvnocode/AGENTS.md) do not need it; only repos meant for collaborators
             without such global rules do.

Without a clone (run inside the target repo):
  irm https://raw.githubusercontent.com/vvnocode/AGENTS.md/main/skills/agent-memory-setup/setup.ps1 | iex
  & ([scriptblock]::Create((irm https://raw.githubusercontent.com/vvnocode/AGENTS.md/main/skills/agent-memory-setup/setup.ps1))) C:\path\to\repo -WithRule
Installed through install.ps1:
  powershell -ExecutionPolicy Bypass -File "$env:USERPROFILE\.agents\skills\agent-memory-setup\setup.ps1" [RepoPath] [-WithRule]

Idempotent: what is already in place is left alone, only what is missing gets added; nothing is deleted or overwritten.
Conflicts it cannot settle (AGENTS.md and CLAUDE.md both plain files with different content) are reported for a human,
the remaining steps still run.

Pure ASCII on purpose (see install.ps1: irm keeps a BOM, -File decodes with the ANSI code page). The Chinese text this
script writes into the target repo is embedded below as base64 UTF-8, byte-identical to what setup.sh writes.
#>
param(
    [string]$RepoPath = '',
    [switch]$WithRule,
    [switch]$Help,
    [Parameter(ValueFromRemainingArguments = $true)][string[]]$Rest = @()
)

# The body lives in one script block so that "irm | iex" does not leak preferences or temporaries into the caller's
# session. Fatal errors use throw, never exit (exit would close the console under iex).
& {
    param([string]$RepoPath, [bool]$WithRule, [bool]$Help, [string[]]$Rest, [string]$ScriptDir)
    $ErrorActionPreference = 'Stop'
    $RawBase = 'https://raw.githubusercontent.com/vvnocode/AGENTS.md/main/skills/agent-memory-setup'
    $Utf8 = New-Object Text.UTF8Encoding $false
    $Warn = 0
    function Ok([string]$Msg)   { Write-Host "* $Msg" }
    # the counter lives in the enclosing script block: bump it there (scope 1 = caller), not a script-scope copy
    function Warn([string]$Msg) { Write-Host "! $Msg"; Set-Variable -Scope 1 -Name Warn -Value ((Get-Variable -Scope 1 -Name Warn -ValueOnly) + 1) }
    function Get-Text([string]$B64) { [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($B64)) }
    # .NET file APIs resolve relative paths against the process working directory, which Push-Location does not change:
    # anchor them at the repo root explicitly.
    # ($Root is read from the enclosing scope through dynamic scoping)
    function Get-RepoFile([string]$Path) { if ([IO.Path]::IsPathRooted($Path)) { $Path } else { Join-Path $Root $Path } }
    function Read-File([string]$Path) { [IO.File]::ReadAllText((Get-RepoFile $Path), [Text.Encoding]::UTF8) }   # BOM detected automatically
    function Write-File([string]$Path, [string]$Text) { [IO.File]::WriteAllText((Get-RepoFile $Path), $Text, $Utf8) }
    # git with the error preference relaxed: Windows PowerShell 5.1 would otherwise turn stderr output into a terminating error.
    # Returns stdout, or $null when git failed.
    function Invoke-Git {
        $prev = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
        try { $out = & git @args 2>$null; if ($LASTEXITCODE -ne 0) { return $null }; return $out } finally { $ErrorActionPreference = $prev }
    }

    # -- Text written into the target repo (base64 of UTF-8, identical to setup.sh) --
    $B64 = @{
        AgentsSkeleton = 'IyBBR0VOVFMubWQKCumhueebruaMh+S7pOato+acrO+8m2BDTEFVREUubWRgIOWPquWQq+S4gOihjCBgQEFHRU5UUy5tZGAg5byV55So5pys5paH5Lu277yM5Lik6ICF5rC46L+c5ZCM5LiA5Lu944CCCg=='
        MemoryIndex    = 'IyDorrDlv4bntKLlvJUKCg=='
        GitignoreBlock = 'IyBDbGF1ZGUg5pys5py66YWN572u77yM5ZCr57ud5a+56Lev5b6E77yM5LiN5YWl5bqT77yIYWdlbnQtbWVtb3J5LXNldHVw77yJCi5jbGF1ZGUvc2V0dGluZ3MubG9jYWwuanNvbgo='
        IndexLinkIgnore = 'IyBkc2gg55qE6K6w5b+G57Si5byV5YWl5Y+j77ya5oyH5ZCRIC5tZW1vcnkvTUVNT1JZLm1kIOeahOacrOacuui9r+mTvu+8jOS4jeWFpeW6k++8iGFnZW50LW1lbW9yeS1zZXR1cO+8iQpBR0VOVFMubG9jYWwubWQK'
        CodexNote      = 'IyDmnKzpobnnm67nmoTorrDlv4bnu5/kuIDlrZjmlL7lnKjku5PlupPlhoUgLm1lbW9yeS/vvIhhZ2VudC1tZW1vcnktc2V0dXDvvInjgIIKIyBDb2RleCDoh6rluKborrDlv4bnhafluLjlvIDlkK/vvJvlsZ7kuo7mnKzku5PlupPnmoTpg6jliIbnlLEgbWVtb3J5LXN5bmMg5ZCM5q2l5Li6IC5tZW1vcnkvY29kZXgtKi5tZO+8jOS4jeWcqOi/memHjOWFs+mXreOAggo='
        RuleSection    = 'CiMjIOmhueebruiusOW/hu+8iOaJgOaciSBBZ2VudCDlhbHnlKjvvIkKCuacrOmhueebrueahOi3qOS8muivneiusOW/huS4gOW+i+WtmOWcqOS7k+WGhSBgLm1lbW9yeS9g77yM6ZqP5Luj56CB5o+Q5Lqk77yb5LiN5L2/55So5ZCE5bel5YW36Ieq5bim55qE5LuT5aSW6K6w5b+G44CCCgotIOS8muivneW8gOWni+WFiOivuyBgLm1lbW9yeS9NRU1PUlkubWRgIOe0ouW8le+8jOWRveS4reWGjeivu+WvueW6lOadoeebru+8m+e0ouW8leavj+adoeS4gOihjO+8mmAtIFvmoIfpophdKOaWh+S7ti5tZCkg4oCUIOaRmOimgWDjgIIKLSDlj6rorrDmjaLkuKrkvJror53ku43mnInnlKjjgIHkuJTku6PnoIHkuI4gR2l0IOWOhuWPsuivu+S4jeWHuuadpeeahOS6i++8mueUqOaIt+WBj+WlveOAgee6oOato+i/h+eahOWBmuazleOAgeWklumDqOi1hOa6kOaMh+mSiOOAgemdnuaYvueEtue6puadn+OAguS4jeiusOS7o+eggee7k+aehOOAgeW3suS/rueahCBidWfjgIHmnKzmrKHkvJror53nmoTkuLTml7bnu5PorrrjgIIKLSDkuIDmnaHorrDlv4bkuIDkuKogYC5tZGDvvJpmcm9udG1hdHRlciDlkKsgYG5hbWVg77yI55+t5qiq57q/IHNsdWfvvInjgIFgZGVzY3JpcHRpb25g77yI5LiA5Y+l6K+d77yM5L6b5Yik5pat55u45YWz5oCn77yJ44CBYG1ldGFkYXRhLnR5cGVg77yIYHVzZXJgIHwgYGZlZWRiYWNrYCB8IGBwcm9qZWN0YCB8IGByZWZlcmVuY2Vg77yJ77yb5q2j5paH5LiA5Liq5LqL5a6e77yMYGZlZWRiYWNrYCAvIGBwcm9qZWN0YCDnsbvpmYQgKipXaHkqKiDkuI4gKipIb3cgdG8gYXBwbHkqKuOAggotIOWGmeWFpeWJjeWFiOafpeW3suacieadoeebru+8muW3suimhuebluWwseabtOaWsO+8jOS4jeaWsOW7uumHjeWkje+8m+WPkeeOsOmUmeivr+eahOiusOW/huebtOaOpeWIoOmZpOOAggo='
    }

    # -- Arguments: accept --with-rule / -h / --help wherever they appear, the remaining token is the repo path --
    $tokens = @(); if ($RepoPath) { $tokens += $RepoPath }; $tokens += $Rest
    $Root = ''
    foreach ($t in $tokens) {
        switch ($t) {
            '--with-rule' { $WithRule = $true }
            '-h'          { $Help = $true }
            '--help'      { $Help = $true }
            default       { $Root = $t }
        }
    }
    if ($Help) {
        Write-Host @"
Usage: setup.ps1 [RepoPath] [-WithRule]        (--with-rule is accepted as well)

  RepoPath   defaults to the git repository that contains the current directory
  -WithRule  append the "project memory" section to AGENTS.md. Machines carrying a cross-tool global rule set
             (for example the "project memory" section of vvnocode/AGENTS.md) do not need it; only repos meant for
             collaborators without such global rules do.

Without a clone, run inside the target repo:
  irm $RawBase/setup.ps1 | iex
  & ([scriptblock]::Create((irm $RawBase/setup.ps1))) C:\path\to\repo -WithRule

Idempotent: existing items are left alone, only missing ones are added; nothing is deleted or overwritten. Conflicts it
cannot settle (AGENTS.md and CLAUDE.md both plain files with different content) are reported for a human.
"@
        return
    }
    if (-not $Root) {
        $top = Invoke-Git rev-parse --show-toplevel
        if (-not $top) { throw 'x the current directory is not inside a git repository; pass the repo path explicitly' }
        $Root = [string]$top
    }
    # git prints forward slashes on Windows and Resolve-Path keeps them; GetFullPath turns them into the native form
    $Root = [IO.Path]::GetFullPath((Resolve-Path -LiteralPath $Root).Path)
    if (-not (Get-Command python -ErrorAction SilentlyContinue)) { Write-Host '! python not found: only the Codex probe hint at the end needs it' }
    Write-Host "=== agent-memory-setup: $Root ==="
    Push-Location -LiteralPath $Root
    try {
        # -- 1) One instruction file: AGENTS.md is the source, CLAUDE.md holds a single import line @AGENTS.md --
        #    Claude Code reads CLAUDE.md when one exists (since v2.1.277 it reads AGENTS.md directly only when there is no
        #    CLAUDE.md / CLAUDE.local.md); Codex / dsh / opencode / pi read AGENTS.md. The import line works on every version
        #    and keeps working if a CLAUDE.local.md is added later. An import line instead of a symlink
        #    needs no privilege and survives a checkout on any platform. Links left by the old approach are migrated here.
        $ImportLine = '@AGENTS.md'
        function Write-Import { Write-File 'CLAUDE.md' ($ImportLine + "`n") }
        $agents = Get-Item -LiteralPath 'AGENTS.md' -Force -ErrorAction SilentlyContinue
        $claude = Get-Item -LiteralPath 'CLAUDE.md' -Force -ErrorAction SilentlyContinue
        # A symlink committed from macOS/Linux is checked out on Windows (core.symlinks=false) as a plain file holding the
        # link text, and the index still records mode 120000: recognise that case.
        $claudeIsCheckedOutLink = $false
        if ($claude -and -not $claude.LinkType -and ((Read-File 'CLAUDE.md').Trim() -eq 'AGENTS.md')) {
            $entry = [string](Invoke-Git ls-files -s CLAUDE.md)
            $claudeIsCheckedOutLink = $entry.StartsWith('120000 ')
        }
        if ($agents -and $agents.LinkType) {
            Warn "AGENTS.md itself is a link (-> $(@($agents.Target)[0])), left unchanged: make AGENTS.md the real file, then rerun"
        } elseif ($claude -and $claude.LinkType) {
            $target = [string](@($claude.Target)[0])
            if ((Split-Path $target -Leaf) -eq 'AGENTS.md') {
                Remove-Item -LiteralPath 'CLAUDE.md' -Force; Write-Import
                Ok 'CLAUDE.md: link replaced by the import line @AGENTS.md (migrated from the old approach)'
            } else {
                Warn "CLAUDE.md is a link to $target, left unchanged: make sure it ends up at AGENTS.md"
            }
        } elseif ($claudeIsCheckedOutLink) {
            # drop the symlink entry from the index so the new plain file is tracked as a regular file, then re-stage it
            Invoke-Git rm --cached --quiet CLAUDE.md | Out-Null
            Write-Import
            Invoke-Git add CLAUDE.md | Out-Null
            Ok 'CLAUDE.md: symlink checked out as plain text replaced by the import line @AGENTS.md and re-staged as a regular file'
        } elseif ($claude -and $agents) {
            if (((Read-File 'CLAUDE.md') -split "`r?`n") -contains $ImportLine) {
                Ok 'CLAUDE.md already imports AGENTS.md'
            } elseif ((Read-File 'CLAUDE.md') -eq (Read-File 'AGENTS.md')) {
                Write-Import; Ok 'CLAUDE.md had the same content as AGENTS.md: replaced by the import line'
            } else {
                Warn 'AGENTS.md and CLAUDE.md are both plain files with different content, left unchanged: merge CLAUDE.md into AGENTS.md by hand, then make CLAUDE.md a single line @AGENTS.md'
            }
        } elseif ($claude) {
            Move-Item -LiteralPath 'CLAUDE.md' -Destination 'AGENTS.md'; Write-Import
            Ok 'only CLAUDE.md existed: renamed to AGENTS.md and wrote the CLAUDE.md import line'
        } elseif ($agents) {
            Write-Import; Ok 'wrote the CLAUDE.md import line @AGENTS.md'
        } else {
            Write-File 'AGENTS.md' (Get-Text $B64.AgentsSkeleton); Write-Import
            Ok 'created AGENTS.md and the CLAUDE.md import line'
        }

        # -- 2) In-repo memory directory --
        New-Item -ItemType Directory -Force '.memory' | Out-Null
        if (Test-Path '.memory/MEMORY.md' -PathType Leaf) { Ok '.memory/MEMORY.md exists' }
        else { Write-File '.memory/MEMORY.md' (Get-Text $B64.MemoryIndex); Ok 'created .memory/MEMORY.md' }

        # -- 3) Claude Code: autoMemoryDirectory -> <repo>\.memory, absolute path, in the untracked settings.local.json --
        #    (the tracked settings.json ignores this key for safety, per the official docs)
        New-Item -ItemType Directory -Force '.claude' | Out-Null
        $settingsPath = '.claude/settings.local.json'
        $want = Join-Path $Root '.memory'
        $cur = $null
        if (Test-Path $settingsPath -PathType Leaf) {
            $raw = (Read-File $settingsPath).Trim()
            if ($raw) { try { $cur = $raw | ConvertFrom-Json } catch { throw "x $settingsPath is not valid JSON, fix it first" } }
        }
        if ($null -eq $cur) { $cur = New-Object PSObject }
        $prop = $cur.PSObject.Properties['autoMemoryDirectory']
        if ($prop -and $prop.Value -eq $want) {
            Ok "$settingsPath already points to $want"
        } else {
            if ($prop) { $prop.Value = $want } else { $cur | Add-Member -NotePropertyName 'autoMemoryDirectory' -NotePropertyValue $want }
            Write-File $settingsPath (($cur | ConvertTo-Json -Depth 20) + "`n")   # only this key changes, the rest is kept
            Ok "wrote $settingsPath (autoMemoryDirectory -> $want)"
        }

        # -- 4) .gitignore: settings.local.json carries a machine-local absolute path, keep it out of the repo --
        $giPath = '.gitignore'; $entry = '.claude/settings.local.json'
        $gi = if (Test-Path $giPath -PathType Leaf) { Read-File $giPath } else { '' }
        if (($gi -split "`r?`n") -contains $entry) {
            Ok ".gitignore already lists $entry"
        } else {
            if ($gi -and -not $gi.EndsWith("`n")) { $gi += "`n" }
            Write-File $giPath ($gi + (Get-Text $B64.GitignoreBlock))
            Ok "appended $entry to .gitignore"
        }

        # -- 5) Codex: its built-in memory stays ON; what belongs to this repo is synced back into .memory/ by memory-sync --
        #    Setups before 2026-09-09 wrote a [memories] block with the three switches false (several wordings). Such a block is
        #    recognised by structure: a [memories] section holding nothing but those keys = false, directly preceded by a comment
        #    block mentioning .memory -- then it is removed as a whole. Any other [memories] section is left alone with a warning.
        New-Item -ItemType Directory -Force '.codex' | Out-Null
        $tomlPath = '.codex/config.toml'
        if (Test-Path $tomlPath -PathType Leaf) {
            $lines = @((Read-File $tomlPath) -split "`n")
            $heads = @(0..($lines.Count - 1) | Where-Object { $lines[$_].Trim() -eq '[memories]' })
            if ($heads.Count -eq 0) {
                Ok "$tomlPath has no [memories] section, unchanged"
            } else {
                $i = $heads[0]; $j = $i + 1
                while ($j -lt $lines.Count -and -not $lines[$j].StartsWith('[')) { $j++ }
                $legacy = ($heads.Count -eq 1); $found = 0
                foreach ($l in $lines[($i + 1)..($j - 1)]) {
                    if ($j -le $i + 1) { break }
                    $t = $l.Trim()
                    if (-not $t -or $t.StartsWith('#')) { continue }
                    if ($t -match '^(generate_memories|use_memories|dedicated_tools)\s*=\s*false$') { $found++ } else { $legacy = $false }
                }
                $k = $i
                while ($k - 1 -ge 0 -and $lines[$k - 1].StartsWith('#')) { $k-- }
                $comment = if ($k -lt $i) { ($lines[$k..($i - 1)]) -join "`n" } else { '' }
                if ($legacy -and $found -gt 0 -and $comment.Contains('.memory')) {
                    # explicit list, and NOT named $rest: the script's own [string[]]$Rest parameter would capture it (names are
                    # case-insensitive) and turn the text into an array that a [string] parameter joins with spaces
                    $keep = New-Object System.Collections.Generic.List[string]
                    for ($x = 0; $x -lt $k; $x++) { $keep.Add($lines[$x]) }
                    for ($x = $j; $x -lt $lines.Count; $x++) { $keep.Add($lines[$x]) }
                    $keptText = ([string]::Join("`n", $keep)).TrimEnd("`r", "`n")
                    if ($keptText.Trim()) { Write-File $tomlPath ($keptText + "`n"); Ok "removed the legacy [memories] off-switch block from $tomlPath" }
                    else { Remove-Item -LiteralPath $tomlPath -Force; Ok "removed $tomlPath (it held only the legacy off-switch block)" }
                } else {
                    Warn "$tomlPath has a custom [memories] section, left unchanged: Codex memories are now synced by memory-sync, decide yourself whether to restore the defaults"
                }
            }
        }
        if (-not (Test-Path $tomlPath -PathType Leaf)) {
            Write-File $tomlPath (Get-Text $B64.CodexNote); Ok "wrote $tomlPath (Codex memory not switched off)"
        }

        # -- 6) dsh: the memory index enters the context at session start, together with the rules --
        #    Claude Code loads the index by itself; every other tool only has the rule "read .memory/MEMORY.md first". dsh
        #    injects rule files as a "use as guidance when applicable" user message placed after the first user message: in
        #    30 days of local sessions (checked 2026-12) none of the 16 applicable ones read the index in its first turn.
        #    dsh loads AGENTS.local.md from the project root down to the working directory as a local overlay and follows
        #    symlinks (verified on 0.2.2-rc.5; the Claude Code and Grok Build docs say they do not read that name, and the
        #    Codex, opencode and Antigravity CLI binaries do not contain it). A relative symlink to the index therefore puts
        #    the index into dsh's context before the first request. A link, not a copy: a copy goes stale as soon as the
        #    index changes. A relative target: it survives moving the repo, and recreated with the same text inside a
        #    worktree it points at that worktree's .memory.
        #    Two roads not taken: dsh's hook bridge plugin is not part of the default install, needs a change to the user's
        #    global profile, and by its own README runs SessionStart hooks detached, so their context may miss the first
        #    request; candidate file names must not contain a path separator, so .memory/MEMORY.md cannot be configured.
        #    An existing AGENTS.local.md (a real file, or a link to somewhere else) belongs to the user: warn, do not touch.
        #    A file symlink needs Developer Mode or an elevated shell on Windows; without it nothing is created (no copy).
        #    WORKTREE_SHARE_NO_SYMLINK=1 simulates the missing privilege (used by the tests, same switch as worktree-share.ps1).
        #    Budget: dsh gives each instruction chain 65536 bytes (its default) and drops the broadest file first when that is
        #    exceeded -- the repo-root AGENTS.md -- leaving only a "Workspace instruction budget" line in the session
        #    (verified on 0.2.2-rc.5). When the rule files plus the index are already over it, the link is not created:
        #    trading the project rules for the index is a bad deal. A link that exists while the index outgrew the budget
        #    later is reported on rerun.
        $IndexLink = 'AGENTS.local.md'
        $ChainBudget = 65536
        $chainBytes = 0
        foreach ($f in @('AGENTS.md', 'CLAUDE.md', '.memory/MEMORY.md')) {
            if (Test-Path -LiteralPath $f -PathType Leaf) { $chainBytes += [IO.File]::ReadAllBytes((Get-RepoFile $f)).Length }
        }
        $overBudget = "AGENTS.md, CLAUDE.md and .memory/MEMORY.md add up to $chainBytes bytes, above dsh's default budget of $ChainBudget bytes per instruction chain: dsh drops the repo-root AGENTS.md entirely. Trim the index (one line per entry) or the rule files, then rerun"
        $indexItem = Get-Item -LiteralPath $IndexLink -Force -ErrorAction SilentlyContinue
        $indexLinked = $false
        if ($indexItem -and $indexItem.LinkType -and (([string](@($indexItem.Target)[0])).Replace('\', '/') -eq '.memory/MEMORY.md')) {
            if ($chainBytes -gt $ChainBudget) { Warn "$IndexLink already points to .memory/MEMORY.md, but $overBudget" } else { Ok "$IndexLink already points to .memory/MEMORY.md" }
            $indexLinked = $true
        } elseif ($indexItem) {
            Warn "$IndexLink exists and is not a link to .memory/MEMORY.md, left unchanged: dsh sessions will not start with the memory index. dsh only reads this file name; to enable it move its content elsewhere, delete it and rerun"
        } elseif ($chainBytes -gt $ChainBudget) {
            Warn "$IndexLink not created: $overBudget"
        } else {
            if ($env:WORKTREE_SHARE_NO_SYMLINK -ne '1') {
                # native separator in the link text; the current location is the repo root, so the relative target resolves
                try { New-Item -ItemType SymbolicLink -Path $IndexLink -Value (Join-Path '.memory' 'MEMORY.md') -ErrorAction Stop | Out-Null; $indexLinked = $true } catch { }
            }
            if ($indexLinked) { Ok "created $IndexLink -> .memory/MEMORY.md (dsh loads the memory index with the rules at session start)" }
            else { Warn "$IndexLink not created: a file symbolic link needs Developer Mode (Settings > For developers) or an elevated shell; enable one and rerun. No copy is made instead: it would go stale as soon as the index changes. Until then dsh sessions do not start with the memory index" }
        }
        # The link is machine-local and stays out of the repo, and so does its ignore rule: it goes into the repository's
        # own .git/info/exclude (untracked, valid for every worktree of the repo). A link that only matters on this machine
        # is no reason to edit the tracked .gitignore -- in a team repo that file belongs to others, in an llm-wiki instance
        # it is part of the skeleton that changes through template releases. Already ignored (for example by a *.local.md
        # rule): write nothing; tracked: the team manages it, leave it alone too (check-ignore is always false for tracked files)
        if ($indexLinked -and -not (Invoke-Git ls-files -- $IndexLink) -and -not (Invoke-Git check-ignore -- $IndexLink)) {
            $excludeRel = [string](Invoke-Git rev-parse --git-path info/exclude)
            $exclude = Get-RepoFile $excludeRel
            New-Item -ItemType Directory -Force (Split-Path $exclude -Parent) | Out-Null
            $ex = if (Test-Path -LiteralPath $exclude -PathType Leaf) { Read-File $exclude } else { '' }
            if ($ex -and -not $ex.EndsWith("`n")) { $ex += "`n" }
            Write-File $exclude ($ex + (Get-Text $B64.IndexLinkIgnore))
            Ok "appended $IndexLink to $excludeRel"
        }

        # -- 7) Memory rules inside AGENTS.md (only with -WithRule): without a global rule set this is the only lever for
        #    Codex / dsh / opencode / pi, whose read/write behaviour comes solely from rule files --
        $agentsNow = Get-Item -LiteralPath 'AGENTS.md' -Force -ErrorAction SilentlyContinue
        if (-not $WithRule) {
            Ok 'no -WithRule: AGENTS.md left alone (the memory read/write rules come from the global rule set)'
        } elseif ($agentsNow -and -not $agentsNow.LinkType -and ((Read-File 'AGENTS.md') -match '\.memory/')) {
            Ok 'AGENTS.md already mentions .memory/, not appended again'
        } elseif ($agentsNow -and -not $agentsNow.LinkType) {
            $a = Read-File 'AGENTS.md'; if (-not $a.EndsWith("`n")) { $a += "`n" }
            Write-File 'AGENTS.md' ($a + (Get-Text $B64.RuleSection))
            Ok 'appended the project-memory section to AGENTS.md'
        }
        # -- 8) worktree sharing hook: after git worktree add, share the main worktree's machine-local assets into the new one --
        #    git worktree add checks out tracked files only; CLAUDE.md / AGENTS.md in team repos, .codex/config.toml, project
        #    skills and an untracked .memory are all missing there. The hook lives in the repository's shared hooks directory,
        #    so every way of creating a worktree (git, Claude --worktree, superpowers) triggers it. The template is
        #    hooks/post-checkout next to this script; __SKILL_DIR__ becomes this skill's absolute path (forward slashes:
        #    the hook is run by sh). The baked-in path must stay valid: prefer the global skill root
        #    ~/.agents/skills/agent-memory-setup (both install modes create it, and it does not move with a dev clone or a
        #    temporary worktree -- run from a worktree, $ScriptDir IS that worktree), then the script directory; under
        #    irm | iex the script directory is unknown: fall back to the managed install location.
        $userHome = if ($env:OS -eq 'Windows_NT') { $env:USERPROFILE } else { $HOME }
        $GlobalSkillDir = Join-Path (Join-Path (Join-Path $userHome '.agents') 'skills') 'agent-memory-setup'
        if (Test-Path (Join-Path $GlobalSkillDir 'worktree-share.sh') -PathType Leaf) {
            $SkillDir = $GlobalSkillDir
        } elseif ($ScriptDir -and (Test-Path (Join-Path $ScriptDir 'worktree-share.sh') -PathType Leaf)) {
            $SkillDir = $ScriptDir
        } else {
            $SkillDir = Join-Path (Join-Path (Join-Path (Join-Path $userHome '.vvnocode') 'rules') 'skills') 'agent-memory-setup'
        }
        $SkillDirFwd = $SkillDir.Replace('\', '/')
        $HookMark = '# agent-memory-setup post-checkout'
        $HookHint = "bash `"$SkillDirFwd/worktree-share.sh`" link `"`$PWD`" || true"
        $hooksPathCfg = [string](Invoke-Git config --get core.hooksPath)
        if (-not (Test-Path (Join-Path $SkillDir 'worktree-share.sh') -PathType Leaf)) {
            Warn "worktree-share.sh not found under ${SkillDir}, hook not installed: run the global installer (vvnocode/AGENTS.md install.ps1) first, then rerun"
        } elseif ($hooksPathCfg) {
            Warn "this repo sets core.hooksPath=$hooksPathCfg so .git/hooks is not used, hook not written: append to that directory's post-checkout, at the end of its flag=1 branch: $HookHint"
        } else {
            $hooksDir = [string](Invoke-Git rev-parse --git-path hooks)
            $hook = Join-Path (Get-RepoFile $hooksDir) 'post-checkout'
            New-Item -ItemType Directory -Force (Split-Path $hook -Parent) | Out-Null
            # A dangling symlink at the hook path (an old llm-wiki bootstrap linked it to scripts/hooks/post-checkout,
            # which was later deleted) must be left alone: Test-Path reports the link itself as a leaf, reading it throws,
            # and WriteAllText follows the link and creates the target file inside the work tree. The link carries the
            # ReparsePoint attribute; a dangling one cannot be opened.
            $dangling = $false
            try {
                if (([IO.File]::GetAttributes($hook) -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
                    try { [IO.File]::OpenRead($hook).Dispose() } catch { $dangling = $true }
                }
            } catch { }   # nothing at the hook path yet
            $foreign = $false
            if ((-not $dangling) -and (Test-Path -LiteralPath $hook -PathType Leaf)) {
                $head = @((Read-File $hook) -split "`r?`n")
                if ($head.Count -gt 5) { $head = $head[0..4] }
                $foreign = -not ($head -contains $HookMark)
            }
            if ($dangling) {
                Warn "$hook is a dangling symlink, left unchanged: delete it once you confirm it is unused, then rerun"
            } elseif ($foreign) {
                Warn "$hook exists and was not written by this skill, left unchanged: append at the end of its flag=1 branch: $HookHint"
            } else {
                $template = [IO.File]::ReadAllText((Join-Path (Join-Path $SkillDir 'hooks') 'post-checkout'), [Text.Encoding]::UTF8)
                # LF only: the hook is executed by sh, a CRLF shebang line would not run
                $body = $template.Replace("`r`n", "`n").Replace('__SKILL_DIR__', $SkillDirFwd)
                [IO.File]::WriteAllText($hook, $body, $Utf8)
                # git needs the execute bit outside Windows (pwsh on macOS / Linux); Windows ignores it
                if ($env:OS -ne 'Windows_NT') { & chmod +x $hook }
                Ok "wrote $hook (worktree sharing hook)"
            }
        }
    } finally {
        Pop-Location
    }

    # -- 9) Two things left for a human --
    Write-Host ''
    Write-Host '-- Codex trust (only if you use Codex; an untrusted project silently ignores .codex/) --'
    Write-Host 'append this to ~/.codex/config.toml:'
    Write-Host ''
    Write-Host ('[projects."' + $Root.Replace('\', '\\') + '"]')
    Write-Host 'trust_level = "trusted"'
    Write-Host ''
    Write-Host '-- Verify --'
    Write-Host 'Claude Code: open a session in this directory and ask it to repeat, without tools, the project instruction about where memory is written'
    $probe = if ($ScriptDir) { Join-Path $ScriptDir 'codex-effective-config.py' } else { '' }   # empty under irm | iex
    if ($probe -and (Test-Path -LiteralPath $probe -PathType Leaf)) {
        Write-Host "Codex: once trusted, run: python `"$probe`" `"$Root`""
    } else {
        Write-Host "Codex: once trusted, run: irm $RawBase/codex-effective-config.py -OutFile `"`$env:TEMP\codex-effective-config.py`"; python `"`$env:TEMP\codex-effective-config.py`" `"$Root`""
    }
    Write-Host 'dsh / opencode / pi: open a session here and ask the same question; they read AGENTS.md'
    $codexHome = if ($env:CODEX_HOME) { $env:CODEX_HOME } else { Join-Path $userHome '.codex' }
    $globalCfg = Join-Path $codexHome 'config.toml'
    $featureOn = (Test-Path -LiteralPath $globalCfg -PathType Leaf) -and ((Read-File $globalCfg) -match '(?m)^\s*memories\s*=\s*true')
    if (-not $featureOn) {
        Write-Host "Codex memory: $globalCfg has no [features] memories = true -- Codex Memories are off by default (unavailable in the EEA / UK / Switzerland); memory-sync has nothing to sync until you turn it on. This script does not enable it"
    }
    Write-Host "Codex memory: stays on; entries belonging to this repo are synced into .memory/codex-*.md by $SkillDir\memory-sync.ps1 (a global hook runs it at session start; run it once by hand to sync existing memories)"
    Write-Host 'worktree: new worktrees get the machine-local assets (rule files, .memory, project skills, Codex config) through the hook; for worktrees created before this setup run once:'
    Write-Host "         pwsh -File `"$SkillDir\worktree-share.ps1`" link <worktree path>   (macOS / Linux: bash `"$SkillDir/worktree-share.sh`" link <worktree path>)"
    if ($Warn -gt 0) { Write-Host ''; Write-Host "! $Warn warning(s) above need a human" }
} -RepoPath $RepoPath -WithRule ([bool]$WithRule) -Help ([bool]$Help) -Rest $Rest -ScriptDir $PSScriptRoot
