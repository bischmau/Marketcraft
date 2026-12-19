[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [ValidateNotNullOrWhiteSpace()]
    [string] $Message
)

$ErrorActionPreference = 'Stop'

$branchRef = git -C $PSScriptRoot symbolic-ref --quiet HEAD
if ($LASTEXITCODE -ne 0) {
    throw 'Check out a local branch before pushing.'
}

$upstream = git -C $PSScriptRoot for-each-ref --format='%(upstream:remotename) %(upstream:remoteref)' -- $branchRef
if ($LASTEXITCODE -ne 0) {
    throw "Could not read the upstream for $branchRef."
}

$remote, $targetRef = $upstream -split ' ', 2
if (!$remote -or $remote -eq '.' -or $targetRef -notlike 'refs/heads/*') {
    throw "Configure a remote upstream branch for $branchRef before pushing."
}

$target = "$remote/$($targetRef.Substring('refs/heads/'.Length))"
if (!$PSCmdlet.ShouldProcess($target, "Commit local changes on $branchRef and push")) {
    return
}

$localOnly = @(':(top)tests', ':(top).marketcraft-fengari-check.tgz')
$stagedLocalFiles = git -C $PSScriptRoot diff --cached --name-only --diff-filter=ACMRT -- @localOnly
if ($LASTEXITCODE -ne 0) {
    throw 'Could not check the staged files.'
}
if ($stagedLocalFiles) {
    throw "Unstage these local test files before pushing: $($stagedLocalFiles -join ', ')"
}

git -C $PSScriptRoot add --all -- . ':(top,exclude)tests' ':(top,exclude).marketcraft-fengari-check.tgz'
if ($LASTEXITCODE -ne 0) {
    throw "Git add failed with exit code $LASTEXITCODE. Push was skipped."
}

$stagedChanges = git -C $PSScriptRoot diff --cached --name-only --
if ($LASTEXITCODE -ne 0) {
    throw 'Could not check for staged changes.'
}
if ($stagedChanges) {
    & (Join-Path $PSScriptRoot 'Check-Marketcraft.ps1')
    git -C $PSScriptRoot commit -m $Message
    if ($LASTEXITCODE -ne 0) {
        throw "Git commit failed with exit code $LASTEXITCODE. Push was skipped."
    }
}

git -C $PSScriptRoot push --no-follow-tags -- $remote "${branchRef}:${targetRef}"
if ($LASTEXITCODE -ne 0) {
    throw "Git push failed with exit code $LASTEXITCODE. The commit is available locally."
}
