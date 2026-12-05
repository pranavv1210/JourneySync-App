param(
    [ValidateSet('none', 'patch', 'minor', 'major')]
    [string]$Bump = 'patch',

    [Parameter(Mandatory = $true)]
    [ValidateNotNullOrEmpty()]
    [string]$Message,

    [switch]$SkipPush
)

$ErrorActionPreference = 'Stop'
$repoRoot = Resolve-Path (Join-Path $PSScriptRoot '..')
$pubspecPath = Join-Path $repoRoot 'pubspec.yaml'
$definesPath = Join-Path $repoRoot 'dart_defines.local.json'
$keyPropertiesPath = Join-Path $repoRoot 'android\key.properties'
$apkPath = Join-Path $repoRoot 'build\app\outputs\flutter-apk\app-sideload-release.apk'
$landingApkPath = Join-Path $repoRoot 'landing\public\journeysync.apk'

function Invoke-Checked([string]$Label, [scriptblock]$Command) {
    Write-Host "`n==> $Label"
    & $Command
    if ($null -ne $LASTEXITCODE -and $LASTEXITCODE -ne 0) {
        throw "$Label failed with exit code $LASTEXITCODE."
    }
}

function Set-Utf8NoBom([string]$Path, [string]$Content) {
    [System.IO.File]::WriteAllText($Path, $Content, [System.Text.UTF8Encoding]::new($false))
}

foreach ($command in @('git', 'flutter', 'dart', 'npm', 'gh')) {
    if (-not (Get-Command $command -ErrorAction SilentlyContinue)) {
        throw "Required command '$command' was not found."
    }
}
foreach ($required in @($pubspecPath, $definesPath, $keyPropertiesPath)) {
    if (-not (Test-Path -LiteralPath $required)) { throw "Required file not found: $required" }
}

$match = Select-String -Path $pubspecPath -Pattern '^version:\s*(\d+)\.(\d+)\.(\d+)\+(\d+)\s*$'
if (-not $match) { throw 'pubspec.yaml does not contain a valid semantic version.' }
$oldVersion = "$($match.Matches[0].Groups[1].Value).$($match.Matches[0].Groups[2].Value).$($match.Matches[0].Groups[3].Value)"
$major = [int]$match.Matches[0].Groups[1].Value
$minor = [int]$match.Matches[0].Groups[2].Value
$patch = [int]$match.Matches[0].Groups[3].Value
$build = [int]$match.Matches[0].Groups[4].Value

switch ($Bump) {
    'major' { $major++; $minor = 0; $patch = 0; $build++ }
    'minor' { $minor++; $patch = 0; $build++ }
    'patch' { $patch++; $build++ }
    'none'  { }
}
$newVersion = "$major.$minor.$patch"
$releaseReportPath = Join-Path $repoRoot 'docs\RELEASE_REPORT.md'

if ($Bump -ne 'none') {
    $pubspecContent = [System.IO.File]::ReadAllText($pubspecPath, [System.Text.Encoding]::UTF8)
    $pubspecContent = [regex]::Replace($pubspecContent, '^version:\s*\d+\.\d+\.\d+\+\d+\s*$', "version: $newVersion+$build", 'Multiline')
    Set-Utf8NoBom $pubspecPath $pubspecContent
}

Invoke-Checked 'Synchronize version metadata' {
    & (Join-Path $PSScriptRoot 'sync-version.ps1')
}
Invoke-Checked 'Version consistency check' {
    dart run tool/check_version_consistency.dart
}

Invoke-Checked 'Landing text encoding check' {
    Push-Location (Join-Path $repoRoot 'landing')
    try {
        node scripts/verify-text-encoding.mjs
    }
    finally {
        Pop-Location
    }
}

Invoke-Checked 'Dart format check' { dart format --output=none --set-exit-if-changed . }
Invoke-Checked 'Flutter analysis' { flutter analyze }
Invoke-Checked 'Flutter tests' { flutter test }
Invoke-Checked 'Landing lint' { npm --prefix landing run lint }
Invoke-Checked 'Landing production build' { npm --prefix landing run build }
Invoke-Checked 'Signed Android release build' {
    # Gradle's Windows wrapper enables command echoing when DEBUG is non-empty.
    # That would print base64-encoded dart defines into release logs.
    $previousDebug = $env:DEBUG
    try {
        $env:DEBUG = ''
        flutter build apk --flavor sideload --release --dart-define-from-file=dart_defines.local.json
    }
    finally {
        $env:DEBUG = $previousDebug
    }
}

Copy-Item -LiteralPath $apkPath -Destination $landingApkPath -Force
$buildHash = (Get-FileHash -LiteralPath $apkPath -Algorithm SHA256).Hash
$landingHash = (Get-FileHash -LiteralPath $landingApkPath -Algorithm SHA256).Hash
if ($buildHash -ne $landingHash) { throw 'Landing APK checksum does not match the release build.' }
Write-Host "APK SHA-256: $buildHash"

$buildToolsRoot = Join-Path $env:LOCALAPPDATA 'Android\Sdk\build-tools'
$aapt = Get-ChildItem -LiteralPath $buildToolsRoot -Filter 'aapt.exe' -Recurse |
    Sort-Object FullName -Descending | Select-Object -First 1 -ExpandProperty FullName
$apkSigner = Get-ChildItem -LiteralPath $buildToolsRoot -Filter 'apksigner.bat' -Recurse |
    Sort-Object FullName -Descending | Select-Object -First 1 -ExpandProperty FullName
if (-not $aapt -or -not $apkSigner) { throw 'Android aapt/apksigner tools were not found.' }
$badging = & $aapt dump badging $apkPath | Select-Object -First 1
if ($badging -notmatch "name='com\.journeysync\.app'" -or
    $badging -notmatch "versionName='$([regex]::Escape($newVersion))'" -or
    $badging -notmatch "versionCode='$build'") {
    throw "APK metadata did not match com.journeysync.app $newVersion+$build. Found: $badging"
}
Invoke-Checked 'APK signature verification' { & $apkSigner verify $apkPath }

$apkLength = (Get-Item -LiteralPath $apkPath).Length
$releaseReport = @"
# JourneySync v$newVersion release report

## Scope

This release was produced by the repository release workflow. See
docs/PHASE_B_1_IMPLEMENTATION.md, docs/PHASE_B_1_SCREEN_ACCEPTANCE.md, and
docs/SUBSCRIPTION_ARCHITECTURE.md for the current dark UI foundation,
screen-level acceptance evidence, subscription status, and limitations.

## Verified artifact

- Version: $newVersion+$build
- Package: com.journeysync.app
- APK: build/app/outputs/flutter-apk/app-sideload-release.apk
- Published APK: landing/public/journeysync.apk
- Size: $apkLength bytes
- SHA-256: $buildHash
- Signature: PASS (apksigner verify)

## Automated verification

- Dart formatting: PASS
- Version consistency: PASS
- Flutter analysis: PASS
- Flutter tests: PASS
- Landing lint and encoding: PASS
- Landing production build: PASS
- APK metadata and signature: PASS
- Secret scan: PASS

## Manual verification limitations

This workflow does not prove Google OAuth provider configuration, Firebase push
delivery, production Supabase state, physical-device background tracking, or
multi-rider behavior. Those require live accounts and device-based acceptance
testing.
"@
Set-Utf8NoBom $releaseReportPath $releaseReport

Invoke-Checked 'Diff whitespace validation' { git -C $repoRoot diff --check }
Invoke-Checked 'Secret scan' {
    $diffText = git -C $repoRoot diff -- . ':(exclude)landing/public/journeysync.apk'
    $secretPattern = '-----BEGIN [A-Z ]*PRIVATE KEY-----|\bservice_role\b\s*[:=]|\bgh[pousr]_[A-Za-z0-9]{20,}|\bsk_live_[A-Za-z0-9]{16,}|\bAIza[0-9A-Za-z_-]{30,}'
    if ($diffText | Select-String -Pattern $secretPattern -CaseSensitive) {
        throw 'Potential secret detected in the release diff.'
    }
}
Invoke-Checked 'Stage intended repository changes' { git -C $repoRoot add -A }
$staged = git -C $repoRoot diff --cached --name-only
if (-not $staged) { throw 'There are no changes to commit.' }
if ($staged -match '(^|/)(\.env|dart_defines\.local\.json|key\.properties|.*\.(jks|keystore|p12))$') {
    throw 'A secret or signing file is staged. Unstage it before continuing.'
}
Invoke-Checked 'Commit release change' { git -C $repoRoot commit -m $Message }

if (-not $SkipPush) {
    Invoke-Checked 'Push current branch' { git -C $repoRoot push origin HEAD }
    $commitSha = (git -C $repoRoot rev-parse HEAD).Trim()
    $runId = $null
    for ($attempt = 0; $attempt -lt 20 -and -not $runId; $attempt++) {
        Start-Sleep -Seconds 6
        $runJson = gh run list --commit $commitSha --limit 5 --json databaseId,workflowName |
            ConvertFrom-Json
        $runId = ($runJson | Where-Object workflowName -eq 'Flutter CI/CD Quality Pipeline' |
            Select-Object -First 1).databaseId
    }
    if (-not $runId) { throw "No GitHub Actions run appeared for commit $commitSha." }
    Invoke-Checked 'GitHub Actions verification' { gh run watch $runId --exit-status }

    $expectedLength = (Get-Item -LiteralPath $landingApkPath).Length
    $deploymentVerified = $false
    for ($attempt = 0; $attempt -lt 30 -and -not $deploymentVerified; $attempt++) {
        try {
            $page = Invoke-WebRequest -Uri 'https://journeysyncrideapp.in/' -UseBasicParsing -TimeoutSec 30
            $apkHead = Invoke-WebRequest -Uri "https://journeysyncrideapp.in/journeysync.apk?v=$newVersion" -Method Head -UseBasicParsing -TimeoutSec 30
            $deploymentVerified =
                $page.StatusCode -eq 200 -and
                $page.Content.Contains("v$newVersion") -and
                $apkHead.StatusCode -eq 200 -and
                [long]$apkHead.Headers['Content-Length'] -eq $expectedLength
        } catch { $deploymentVerified = $false }
        if (-not $deploymentVerified) { Start-Sleep -Seconds 10 }
    }
    if (-not $deploymentVerified) { throw 'Landing deployment did not serve the expected version and APK size in time.' }
    Write-Host "CI and landing deployment verified for commit $commitSha."
}

Write-Host "Released version: $newVersion+$build"
Write-Host "Landing APK: $landingApkPath"
