$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot
$version = '1.8.1'
$archive = "Luma-Island-$version-Windows-x64.zip"
$releaseBase = "https://github.com/Otkusi/luma-island-updates/releases/download/v$version"
function Get-VerifiedFile($url, $destination, $digest) {
    & curl.exe -fLsS --retry 3 -o $destination $url
    if ($LASTEXITCODE -ne 0) { throw "Download failed for $url" }
    if ((Get-FileHash -LiteralPath $destination).Hash -ne $digest) { throw "Checksum mismatch for $destination" }
}
Get-VerifiedFile "$releaseBase/$archive" $archive 'e354559d637561044be4402268d263b3aaea4315283c8ea80ba44453299d4daf'
Expand-Archive -LiteralPath $archive -DestinationPath 'payload' -Force
& npm ci --no-audit --no-fund --ignore-scripts
if ($LASTEXITCODE -ne 0) { throw 'Build dependencies failed' }
& node prepare.mjs payload
if ($LASTEXITCODE -ne 0) { throw 'Application build failed' }
& node verify.mjs payload
if ($LASTEXITCODE -ne 0) { throw 'Application regression check failed' }
$tool = Join-Path $env:TEMP 'innosetup-6.5.4.exe'
Get-VerifiedFile 'https://github.com/jrsoftware/issrc/releases/download/is-6_5_4/innosetup-6.5.4.exe' $tool 'fa73bf47a4da250d185d07561c2bfda387e5e20db77e4570004cf6a133cc10b1'
$compiler = Join-Path $env:TEMP 'luma-inno-6.5.4'
$result = Start-Process -FilePath $tool -ArgumentList @('/VERYSILENT','/CURRENTUSER','/SUPPRESSMSGBOXES','/NORESTART',"/DIR=`"$compiler`"") -PassThru -Wait
if ($result.ExitCode -ne 0) { throw "Compiler setup exited with $($result.ExitCode)" }
& (Join-Path $compiler 'ISCC.exe') 'Luma-Island.iss'
if ($LASTEXITCODE -ne 0) { throw "ISCC failed with $LASTEXITCODE" }
