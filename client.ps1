# GOSTC user client. Run with PowerShell 7.4+ in your own Windows profile.
[CmdletBinding()]
param(
    [ValidateSet('auto','install','upgrade','check')][string]$Mode = 'auto',
    [string]$Directory = (Join-Path $HOME 'GOSTC-Client')
)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
if (-not $IsWindows -or $PSVersionTable.PSVersion -lt [version]'7.4') { throw 'Use PowerShell 7.4 or newer on Windows.' }
$arch = switch ([Runtime.InteropServices.RuntimeInformation]::OSArchitecture.ToString()) {
    'X64' { 'amd64' }
    'Arm64' { 'arm64' }
    default { throw 'Only Windows x64 and ARM64 are supported.' }
}
$repo = 'jia42520/GOSTC-Releases'
$releases = "https://github.com/$repo/releases"
$format = '^v([0-9]{1,5})\.([0-9]{1,5})\.([0-9]{1,5})-6b\.([0-9]{8})-([1-9][0-9]{0,8})\z'
$baseName = "gostc-client-6b-windows-$arch"
$asset = "$baseName.zip"
$files = @('agent/gostc.exe','connect.ps1','FRP-NOTICES.txt','START.txt','SHA256SUMS.txt')
if ($arch -eq 'amd64') { $files += 'agent/gostc-gui.exe' }

function Receive-GostcFile([string]$Url, [string]$File, [int]$Limit = 1048576) {
    $lookup = $File -eq 'latest'
    for ($attempt=0; $attempt -lt 4; $attempt++) {
        $http = $null
        try {
            $handler = [Net.Http.HttpClientHandler]::new()
            $handler.AllowAutoRedirect = $false
            $http = [Net.Http.HttpClient]::new($handler)
            $http.Timeout = [timespan]::FromSeconds($(if ($Limit -gt 1048576) { 900 } else { 60 }))
            $http.MaxResponseContentBufferSize = $Limit
            $uri = [uri]$Url
            if ($lookup) { $http.DefaultRequestHeaders.Add('Cache-Control','no-cache') }
            for ($hop=0; $hop -le 5; $hop++) {
                if ($uri.Scheme -cne 'https' -or $uri.UserInfo) { throw 'Unsafe redirect.' }
                $response = $http.GetAsync($uri).GetAwaiter().GetResult()
                try {
                    $code = [int]$response.StatusCode
                    if ($lookup) {
                        if ($code -ne 302) { throw 'Invalid release lookup.' }
                        return $response.Headers.Location.OriginalString
                    }
                    if ($code -in @(301,302,303,307,308)) {
                        $uri = [uri]::new($uri,$response.Headers.Location)
                        continue
                    }
                    if ($code -ne 200) { throw 'Download failed.' }
                    $bytes = $response.Content.ReadAsByteArrayAsync().GetAwaiter().GetResult()
                    if (-not $bytes.Length -or $bytes.Length -gt $Limit) { throw 'Invalid length.' }
                    [IO.File]::WriteAllBytes((Join-Path $work $File),$bytes)
                    return
                } finally { $response.Dispose() }
            }
            throw 'Too many redirects.'
        } catch {
            if ($attempt -eq 3) { throw "Unable to download $File after 4 attempts." }
            Write-Warning "Retrying $File ($($attempt+1)/3)"
            Start-Sleep -Seconds (1 -shl $attempt)
        } finally { if ($null -ne $http) { $http.Dispose() } }
    }
}

function Get-GostcDigest([string]$Path) {
    return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()
}
function Read-GostcManifest([string]$Path, [bool]$Inner) {
    $table = [Collections.Generic.Dictionary[string,string]]::new([StringComparer]::Ordinal)
    foreach ($line in [IO.File]::ReadAllLines($Path)) {
        if ($line -cnotmatch '^([0-9a-f]{64})  ([a-zA-Z0-9][a-zA-Z0-9_./-]*)\z') { throw 'Invalid checksum list.' }
        $name = $Matches[2]
        if ($Inner) {
            if ($name -cnotin $files -or $name -ceq 'SHA256SUMS.txt') { throw 'Invalid internal filename.' }
        } elseif ($name.Contains('/')) { throw 'Invalid release filename.' }
        $table.Add($name,$Matches[1])
    }
    return $table
}
function Assert-GostcPath([string]$Path, [bool]$Folder) {
    $item = Get-Item -LiteralPath $Path -Force
    if ($item.PSIsContainer -ne $Folder -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        throw 'Use a private regular directory, without reparse points.'
    }
}
function Assert-GostcVersion([string]$Path) {
    Assert-GostcPath $Path $false
    $prior = [regex]::Match([IO.File]::ReadAllText($Path).Trim(),$format)
    if (-not $prior.Success) { throw 'Invalid local version record.' }
    $latest = [regex]::Match($tag,$format)
    foreach ($index in 1..5) {
        $a = [int]$prior.Groups[$index].Value
        $b = [int]$latest.Groups[$index].Value
        if ($a -gt $b) { throw 'Refusing a downgrade.' }
        if ($a -lt $b) { return }
    }
}
function Assert-GostcExecutable([string]$Path) {
    $reader = [IO.BinaryReader]::new([IO.File]::OpenRead($Path))
    try {
        if ($reader.ReadUInt16() -ne 0x5a4d) { throw 'Not a PE file.' }
        $reader.BaseStream.Position = 60
        $reader.BaseStream.Position = $reader.ReadInt32()
        $expected = if ($arch -eq 'amd64') { 0x8664 } else { 0xaa64 }
        if ($reader.ReadUInt32() -ne 0x4550 -or $reader.ReadUInt16() -ne $expected) { throw 'Wrong CPU architecture.' }
    } finally { $reader.Dispose() }
}
function Expand-GostcClient {
    [void][IO.Directory]::CreateDirectory((Join-Path $fresh 'agent'))
    $zip = [IO.Compression.ZipFile]::OpenRead((Join-Path $work $asset))
    try {
        if ($zip.Entries.Count -ne $files.Count) { throw 'Unexpected ZIP layout.' }
        foreach ($file in $files) {
            $entry = $zip.GetEntry("$baseName/$file")
            if ($null -eq $entry -or $entry.Length -lt 1 -or $entry.Length -gt 134217728) {
                throw "Invalid ZIP member $file"
            }
            [IO.Compression.ZipFileExtensions]::ExtractToFile($entry,(Join-Path $fresh $file))
        }
    } finally { $zip.Dispose() }
    $expected = Read-GostcManifest (Join-Path $fresh 'SHA256SUMS.txt') $true
    foreach ($file in $files) {
        if ($file -ceq 'SHA256SUMS.txt') { continue }
        $item = Join-Path $fresh $file
        if ((Get-GostcDigest $item) -cne $expected[$file]) { throw "Internal SHA-256 failed for $file" }
        if ($file.EndsWith('.exe')) { Assert-GostcExecutable $item }
    }
    [IO.File]::WriteAllText((Join-Path $fresh '.gostc-release'),$tag)
}
function Install-GostcFiles {
    if (-not (Test-Path -LiteralPath $Directory)) {
        if ($Mode -eq 'upgrade') { throw 'No client found. Use -Directory to select the original folder.' }
        [IO.Directory]::Move($fresh,$Directory)
        return
    }
    if ($Mode -eq 'install') { throw 'Destination already exists.' }
    Assert-GostcPath $Directory $true
    Assert-GostcPath (Join-Path $Directory 'agent') $true
    $settings = Join-Path $Directory 'settings'
    if (Test-Path -LiteralPath $settings) { Assert-GostcPath $settings $true }
    $marker = Join-Path $Directory '.gostc-release'
    if (Test-Path -LiteralPath $marker) { Assert-GostcVersion $marker }
    $same = $true
    foreach ($file in $files) {
        $item = Join-Path $Directory $file
        Assert-GostcPath $item $false
        if ((Get-GostcDigest $item) -cne (Get-GostcDigest (Join-Path $fresh $file))) { $same = $false }
    }
    if ($same) { Write-Host 'Already current. No files replaced.'; return }
    $backup = Join-Path $Directory ('.backup.' + [guid]::NewGuid().ToString('N'))
    [void][IO.Directory]::CreateDirectory((Join-Path $backup 'agent'))
    $done = [Collections.Generic.Stack[string]]::new()
    try {
        foreach ($file in ($files + '.gostc-release')) {
            $src = Join-Path $fresh $file
            $dest = Join-Path $Directory $file
            if ($file -ceq '.gostc-release' -and -not [IO.File]::Exists($dest)) {
                [IO.File]::Move($src,$dest)
            } else {
                [IO.File]::Replace($src,$dest,(Join-Path $backup $file))
            }
            $done.Push($file)
        }
    } catch {
        $failed = $false
        while ($done.Count) {
            $file = $done.Pop()
            $copy = Join-Path $backup $file
            $dest = Join-Path $Directory $file
            try {
                if ([IO.File]::Exists($copy)) { [IO.File]::Move($copy,$dest,$true) }
                else { [IO.File]::Delete($dest) }
            } catch { $failed = $true }
        }
        if ($failed) { throw "Recovery incomplete. Check $backup" }
        throw 'Update stopped. Original files restored. Close running clients and retry.'
    }
    Write-Host "Previous program files saved in $backup. Settings and keys preserved."
}

$lock = $null
if (-not [IO.Path]::IsPathFullyQualified($Directory)) { throw 'Use a full client path.' }
$Directory = [IO.Path]::TrimEndingDirectorySeparator([IO.Path]::GetFullPath($Directory))
$parent = [IO.Path]::GetDirectoryName($Directory)
if ($Mode -eq 'check') { $parent = [IO.Path]::GetTempPath() }
else { Assert-GostcPath $parent $true }
$work = Join-Path $parent ('.gostc-client.' + [guid]::NewGuid().ToString('N'))
$fresh = Join-Path $work 'new'
[void][IO.Directory]::CreateDirectory($work)
try {
    if ($Mode -ne 'check') {
        $lock = [IO.FileStream]::new("$Directory.install-lock",'CreateNew','Write','None',1,[IO.FileOptions]::DeleteOnClose)
    }
    $url = Receive-GostcFile "$releases/latest?gostc=$([guid]::NewGuid().ToString('N'))" 'latest'
    $prefix = "$releases/tag/"
    if (-not $url.StartsWith($prefix,[StringComparison]::Ordinal)) { throw 'Unexpected release source.' }
    $tag = $url.Substring($prefix.Length)
    if ($tag -cnotmatch $format) { throw 'Unexpected stable version format.' }
    Write-Host "GOSTC $tag Windows $arch"
    $base = "$releases/download/$tag"
    Receive-GostcFile "https://raw.githubusercontent.com/$repo/$tag/SHA256SUMS.txt" 'pins'
    Receive-GostcFile "$base/SHA256SUMS.txt" 'SHA256SUMS.txt'
    $pins = Join-Path $work 'pins'
    if ((Get-GostcDigest $pins) -cne (Get-GostcDigest (Join-Path $work 'SHA256SUMS.txt'))) {
        throw 'Tag and release checksums differ.'
    }
    $sums = Read-GostcManifest $pins $false
    if (-not $sums.ContainsKey($asset)) { throw 'Missing client checksum.' }
    Receive-GostcFile "$base/$asset" $asset 134217728
    if ((Get-GostcDigest (Join-Path $work $asset)) -cne $sums[$asset]) { throw 'ZIP SHA-256 mismatch.' }
    Expand-GostcClient
    Write-Host "Verified SHA-256 and PE architecture for $asset"
    if ($Mode -ne 'check') {
        Install-GostcFiles
        Write-Host "Start the client with connect.ps1 in $Directory"
    }
} finally {
    if ($null -ne $lock) { $lock.Dispose() }
    [IO.Directory]::Delete($work,$true)
}
