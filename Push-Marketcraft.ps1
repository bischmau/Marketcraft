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
if (!$PSCmdlet.ShouldProcess($target, "Commit staged changes on $branchRef and push")) {
    return
}

git -C $PSScriptRoot commit -m $Message
if ($LASTEXITCODE -ne 0) {
    throw "Git commit failed with exit code $LASTEXITCODE. Push was skipped."
}

git -C $PSScriptRoot push --no-follow-tags -- $remote "${branchRef}:${targetRef}"
if ($LASTEXITCODE -ne 0) {
    throw "Git push failed with exit code $LASTEXITCODE. The commit is available locally."
}
