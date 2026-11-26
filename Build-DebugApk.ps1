
[CmdletBinding()]
param(
    [string] $FlutterRoot,
    [string] $OutputDirectory = (Join-Path $PSScriptRoot 'apk'),
    [switch] $SkipChecks
)

$ErrorActionPreference = 'Stop'
Set-Location -LiteralPath $PSScriptRoot

if (-not $FlutterRoot -and $env:FLUTTER_ROOT) { $FlutterRoot = $env:FLUTTER_ROOT }
if ($FlutterRoot) {
    $flutter = Join-Path $FlutterRoot 'bin\flutter.bat'
    if (-not (Test-Path -LiteralPath $flutter -PathType Leaf)) {
        throw "Flutter SDK not found under $FlutterRoot."
    }
} else {
    $tool = Get-Command flutter -CommandType Application -ErrorAction SilentlyContinue
    if (-not $tool) {
        throw 'Flutter SDK missing. Install it and add flutter to PATH, or pass -FlutterRoot with the SDK folder.'
    }
    $flutter = $tool.Source
}

function Invoke-Flutter {
    & $flutter @args
    if ($LASTEXITCODE -ne 0) { throw "flutter $($args -join ' ') exited with code $LASTEXITCODE." }
}

Invoke-Flutter --version
if (-not (Test-Path -LiteralPath 'android\app\src\main\AndroidManifest.xml')) {
    Invoke-Flutter create --no-pub --platforms=android --org com.onskore.demo --project-name onskore_batch_one .
}

$manifestPath = 'android\app\src\main\AndroidManifest.xml'
$manifest = Get-Content -LiteralPath $manifestPath -Raw
$manifest = $manifest.Replace('android:label="onskore_batch_one"', 'android:label="Onskore"')
Set-Content -LiteralPath $manifestPath -Value $manifest -Encoding utf8
Copy-Item -Path 'android_branding\res\*' -Destination 'android\app\src\main\res' -Recurse -Force

Invoke-Flutter pub get
if (-not $SkipChecks) {
    Invoke-Flutter analyze --no-fatal-infos --no-fatal-warnings
    Invoke-Flutter test
}
Invoke-Flutter build apk --debug

$apk = 'build\app\outputs\flutter-apk\app-debug.apk'
if (-not (Test-Path -LiteralPath $apk -PathType Leaf) -or (Get-Item -LiteralPath $apk).Length -lt 1000000) {
    throw 'Flutter did not produce the expected debug APK.'
}
New-Item -ItemType Directory -Path $OutputDirectory -Force | Out-Null
$destination = Join-Path $OutputDirectory 'app-debug.apk'
Copy-Item -LiteralPath $apk -Destination $destination -Force
Get-Item -LiteralPath $destination | Select-Object FullName, Length
Get-FileHash -LiteralPath $destination -Algorithm SHA256

