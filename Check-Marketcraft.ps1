$ErrorActionPreference = 'Stop'

git -C $PSScriptRoot -c core.whitespace=cr-at-eol diff --check HEAD -- . ':(top,exclude)tests' ':(top,exclude).marketcraft-fengari-check.tgz'
if ($LASTEXITCODE -ne 0) {
    throw 'Git diff check failed.'
}

$source = Join-Path $PSScriptRoot 'Marketcraft'
$tocVersion = @(Select-String -LiteralPath (Join-Path $source 'Marketcraft.toc') -Pattern '^## Version:\s*(\d+\.\d+\.\d+)\s*$')
$guideVersion = @(Select-String -LiteralPath (Join-Path $source 'README.txt') -Pattern '^Marketcraft (\d+\.\d+\.\d+)(?:\s.*)?$')
if ($tocVersion.Count -ne 1 -or $guideVersion.Count -ne 1 -or
    $tocVersion[0].Matches[0].Groups[1].Value -ne $guideVersion[0].Matches[0].Groups[1].Value) {
    throw 'Marketcraft.toc and README.txt must declare the same version.'
}

$node = Get-Command node -CommandType Application -ErrorAction SilentlyContinue
if (!$node) {
    throw 'Node.js is required to run the bundled Lua parser. Add node to PATH and retry.'
}
$parser = Join-Path $PSScriptRoot 'tools/luaparse-0.3.1/luaparse.js'
$luaFiles = @(Get-ChildItem -LiteralPath $source -Filter '*.lua' -File -Recurse | Sort-Object FullName)
if (!$luaFiles) {
    throw "No Lua files found in '$source'."
}
$luaPaths = $luaFiles.FullName

@'
const fs = require('node:fs');
const [parserPath, ...files] = process.argv.slice(2);
const parser = require(parserPath);
for (const file of files) {
    try {
        parser.parse(fs.readFileSync(file, 'utf8'), { luaVersion: '5.1' });
        console.log('Lua 5.1 OK: ' + file);
    } catch (error) {
        console.error(file + ': ' + error.message);
        process.exitCode = 1;
    }
}
'@ | & $node.Source - $parser @luaPaths
if ($LASTEXITCODE -ne 0) {
    throw 'Lua 5.1 syntax check failed.'
}
