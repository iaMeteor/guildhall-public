# Build unsigned internal MSIX packages in a fresh Windows Actions checkout.
[CmdletBinding()]
param([Parameter(Mandatory)][ValidateRange(1,65535)][int]$Revision)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path "$PSScriptRoot/../..").Path
$app = Join-Path $root 'src/GuildHall.App'
$out = Join-Path $root 'dist/preview'
New-Item -ItemType Directory -Path $out | Out-Null
$version = "0.1.0.$Revision"
$publisher = 'CN=GuildHall Unsigned, OID.2.25.311729368913984317654407730594956997722=1'
$path = Join-Path $app 'Package.appxmanifest'
$original = [IO.File]::ReadAllBytes($path)
try {
    [xml]$manifest = Get-Content -Raw $path
    $manifest.Package.Identity.Name = 'CodeByVoid.GuildHall.Preview'
    $manifest.Package.Identity.Version = $version
    $manifest.Package.Identity.Publisher = $publisher
    $manifest.Save($path)
    foreach ($platform in 'x64','ARM64') {
        $rid = 'win-' + $platform.ToLowerInvariant()
        $stage = Join-Path $env:RUNNER_TEMP "msix-$platform"
        dotnet build "$app/GuildHall.App.csproj" -c Release -r $rid --self-contained true `
            "-p:Platform=$platform" '-p:GuildHallPreview=true' '-p:AppxSymbolPackageEnabled=false' `
            '-p:AppxPackageSigningEnabled=false' '-p:AppxBundle=Never' `
            '-p:WindowsAppSDKSelfContained=true' '-p:AppxAutoIncrementPackageRevision=false' `
            '-p:UapAppxPackageBuildMode=SideloadOnly' "-p:AppxPackageDir=$stage\"
        if ($LASTEXITCODE) { throw "MSIX build failed for $platform" }
        $packages = @(Get-ChildItem -Path $stage -Recurse -Filter '*.msix' -File |
            Where-Object FullName -NotMatch '[\\/]Dependencies[\\/]')
        if ($packages.Count -ne 1) { throw "Expected one MSIX for $platform, got $($packages.Count)" }
        $archive = [IO.Compression.ZipFile]::OpenRead($packages[0].FullName)
        try {
            $reader = [IO.StreamReader]::new($archive.GetEntry('AppxManifest.xml').Open())
            try { [xml]$actual = $reader.ReadToEnd() } finally { $reader.Dispose() }
            $id = $actual.Package.Identity
            if ($id.Version -ne $version -or $id.Publisher -ne $publisher -or
                $id.ProcessorArchitecture -ne $platform -or $id.Name -ne 'CodeByVoid.GuildHall.Preview' -or
                !$archive.GetEntry('GuildHall.App.exe') -or $archive.GetEntry('AppxSignature.p7x')) {
                throw "Unexpected MSIX identity, signature or payload for $platform"
            }
        } finally { $archive.Dispose() }
        $name = "GuildHall-$version-$rid-unsigned.msix"
        Copy-Item $packages[0].FullName "$out/$name"
        $sha = (Get-FileHash "$out/$name" -Algorithm SHA256).Hash.ToLowerInvariant()
        Set-Content "$out/$name.sha256" "$sha  $name" -Encoding ascii
    }
} finally { [IO.File]::WriteAllBytes($path,$original) }
