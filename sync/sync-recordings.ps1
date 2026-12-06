# Sends the in-game recordings of Command Center (CommandCenterCollect), Questicus
# (QuesticusCollect) and ForeverDB's collector (DBCollectorData) to the addon repository (collected/ folder), where ForeverDB picks them up.
# Only those recording blocks are copied out of the SavedVariables files - never your settings,
# whispers or anything else. Each WoW account becomes one file per addon, named by a hash.
# Run by the scheduled task that install-sync.ps1 sets up (daily and at logon).
#
# ForeverDB's own collector (DBCollectorData, addon folder ForeverDB_Collector) is sent too, one file
# per batch: dbc-<account hash>-e<batch>.lua.
# Option "clear after sending": once a batch has arrived on GitHub, a receipt is written to
# AddOns\ForeverDB_Collector\Sent.lua; at the next login the collector drops that batch and starts the
# next one, so the same data is never kept, sent or counted twice.
#   turn it on / off for good:   sync-recordings.ps1 -SetClear on      (or off)
#   just this run:               sync-recordings.ps1 -ClearAfterSend
param(
  [string]$WowPath  = "D:\Blizzard\World of Warcraft\_forever_",
  [string]$RepoPath = "$env:USERPROFILE\CommandCenter-repo",
  [switch]$ClearAfterSend,
  [ValidateSet("", "on", "off")][string]$SetClear = ""
)
$ErrorActionPreference = "Stop"
$clearFlag = Join-Path $RepoPath "sync\clear-after-send.on"      # not in git: stays through the reset below
if ($SetClear -eq "on")  { Set-Content -Path $clearFlag -Value "on" -Encoding ASCII; Write-Host "Clear after sending: ON"; exit 0 }
if ($SetClear -eq "off") { Remove-Item $clearFlag -ErrorAction SilentlyContinue; Write-Host "Clear after sending: OFF"; exit 0 }
$clear = $ClearAfterSend -or (Test-Path $clearFlag)
$log = Join-Path $RepoPath "sync\last-sync.log"
function Log($m) { $line = "$(Get-Date -Format s)  $m"; Write-Host $line; Add-Content -Path $log -Value $line -ErrorAction SilentlyContinue }

if (-not (Test-Path (Join-Path $RepoPath ".git"))) { throw "Repository not found at $RepoPath - run install-sync.ps1 first." }
Set-Location $RepoPath
# this folder is only a sync copy: always start from what's on GitHub (your recordings are written
# again from the SavedVariables below, so nothing is lost)
git fetch --quiet origin 2>&1 | Out-Null
if ($LASTEXITCODE -ne 0) { Log "Could not reach GitHub (fetch failed) - check your internet / GitHub sign-in."; exit 1 }
git reset --hard --quiet origin/main 2>&1 | Out-Null
# git refuses to commit without a name and e-mail: give this sync copy its own
if (-not (git config user.email)) {
  git config user.name "Recordings sync"
  git config user.email "recordings-sync@users.noreply.github.com"
}

$outDir = Join-Path $RepoPath "collected"
New-Item -ItemType Directory -Force -Path $outDir | Out-Null
$sha = [System.Security.Cryptography.SHA256]::Create()
$found = 0
$sources = @(
  @{ File = "CommandCenter.lua"; Var = "CommandCenterCollect"; Prefix = "rec-" },
  @{ File = "Questicus.lua";     Var = "QuesticusCollect";     Prefix = "qrec-" }
)
Get-ChildItem -Path (Join-Path $WowPath "WTF\Account") -Directory -ErrorAction SilentlyContinue | ForEach-Object {
  $account = $_
  $hash = ($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($account.Name)) | ForEach-Object { $_.ToString("x2") }) -join ""
  foreach ($src in $sources) {
    $sv = Join-Path $account.FullName ("SavedVariables\" + $src.File)
    if (-not (Test-Path $sv)) { continue }
    $text = Get-Content -Raw -Encoding UTF8 $sv
    # WoW writes each top-level variable as "Name = {" ... and closes it with "}" at column 0
    $m = [regex]::Match($text, "(?ms)^" + $src.Var + "\s*=\s*\{.*?^\}\s*$")
    if (-not $m.Success) { continue }
    $block = $m.Value -replace '(?m)^\t\["recent"\] = \{.*?^\t\},\r?\n', ''   # skip the corpse de-dup list
    $dest = Join-Path $outDir ($src.Prefix + $hash.Substring(0, 12) + ".lua")
    Set-Content -Path $dest -Value $block -Encoding UTF8 -NoNewline
    $found++
  }
}

# ForeverDB's collector: one file per batch (epoch). A batch that was cleared in game never comes back,
# so batches add up in the database; within a batch the newest copy replaces the older one.
$receipts = @{}      # collector id -> @{ e = batch; s = saved stamp; file = name in collected/ }
Get-ChildItem -Path (Join-Path $WowPath "WTF\Account") -Directory -ErrorAction SilentlyContinue | ForEach-Object {
  $account = $_
  $sv = Join-Path $account.FullName "SavedVariables\ForeverDB_Collector.lua"
  if (-not (Test-Path $sv)) { return }
  $text = Get-Content -Raw -Encoding UTF8 $sv
  $m = [regex]::Match($text, "(?ms)^DBCollectorData\s*=\s*\{.*?^\}\s*$")
  if (-not $m.Success) { return }
  $block = $m.Value
  $id    = [regex]::Match($block, '(?m)^\t\["id"\] = "([0-9a-z]+)",').Groups[1].Value
  $epoch = [regex]::Match($block, '(?m)^\t\["epoch"\] = (\d+),').Groups[1].Value
  $saved = [regex]::Match($block, '(?m)^\t\["saved"\] = (\d+),').Groups[1].Value
  if (-not $id -or -not $epoch) { return }
  # working lists stay on the PC (corpse de-dup, what still waits for an in-game hub)
  $block = $block -replace '(?ms)^\t\["recent"\] = \{.*?^\t\},\r?\n', ''
  $block = $block -replace '(?ms)^\t\["pend"\] = \{.*?^\t\},\r?\n', ''
  $hash = ($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($account.Name)) | ForEach-Object { $_.ToString("x2") }) -join ""
  $name = "dbc-" + $hash.Substring(0, 12) + "-e" + $epoch + ".lua"
  Set-Content -Path (Join-Path $outDir $name) -Value $block -Encoding UTF8 -NoNewline
  if ($saved) { $receipts[$id] = @{ e = $epoch; s = $saved; file = $name } }
  $found++
}
function Write-Receipts {
  # Tell the collector (a) that this PC uploads - so in game it takes other players' findings to send on
  # and doesn't hand its own to others - and (b), with "clear after sending", which batches arrived.
  $dir = Join-Path $WowPath "Interface\AddOns\ForeverDB_Collector"
  if (-not (Test-Path $dir)) { return }
  $lines = @("-- written by sync-recordings.ps1", "DBCollectorSync = " + [DateTimeOffset]::UtcNow.ToUnixTimeSeconds(), "DBCollectorSent = {")
  if ($clear) {
    foreach ($id in $receipts.Keys) {
      $r = $receipts[$id]
      $lines += ('  ["' + $id + '"] = { e = ' + $r.e + ', s = ' + $r.s + ', clear = true },')
    }
  }
  $lines += "}"
  [IO.File]::WriteAllText((Join-Path $dir "Sent.lua"), ($lines -join "`r`n") + "`r`n", (New-Object Text.ASCIIEncoding))
  if ($clear -and $receipts.Count -gt 0) { Log "Receipt written for $($receipts.Count) collector batch(es): cleared at the next login." }
}

if ($found -eq 0) { Write-Receipts; Log "No recordings found under $WowPath (play with Command Center or Questicus first, then log out or /reload)."; exit 0 }

git add collected | Out-Null
git diff --cached --quiet
if ($LASTEXITCODE -eq 0) { Log "No new recordings."; Write-Receipts; exit 0 }      # (already on GitHub)
git commit -m "Recordings $(Get-Date -Format yyyy-MM-dd)" --quiet
if ($LASTEXITCODE -ne 0) { Log "Commit failed (git said no) - nothing was sent."; exit 1 }
git push --quiet origin HEAD:main
if ($LASTEXITCODE -ne 0) { Log "Push failed - check your GitHub sign-in (Git Credential Manager)."; exit 1 }
Log "Pushed $found recording file(s)."
Write-Receipts
