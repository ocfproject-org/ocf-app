# SPDX-License-Identifier: Apache-2.0
#Requires -Version 7.0
param([Parameter(Mandatory)][string]$Work,[Parameter(Mandatory)][ValidateSet('upgrade-locale','copy-handoff')][string]$Mode)
$ErrorActionPreference='Stop'
if ($env:GITHUB_ACTIONS -cne 'true' -or $env:RUNNER_ENVIRONMENT -cne 'github-hosted' -or
    $env:GITHUB_REPOSITORY -cne 'ocfproject-org/ocf-app' -or $env:GITHUB_EVENT_NAME -cne 'push' -or
    $env:GITHUB_JOB -cne 'windows' -or $env:GITHUB_REF -cne 'refs/heads/qa/windows-public-alpha283-acceptance-20261225' -or
    $env:GITHUB_WORKFLOW_REF -cne 'ocfproject-org/ocf-app/.github/workflows/windows-public-release-acceptance.yml@refs/heads/qa/windows-public-alpha283-acceptance-20261225') {
    throw 'Only the dedicated read-only public Windows hosted workflow may run.'
}
$null=New-Item -ItemType Directory -Path $Work
$releases=@(
    @{Tag='v0.1.0-alpha.279';Source='33ad00e2afcfd318b7252050d2f2d22b7e6c7bae';Id=496602167;Assets=@(
        @{Name='ocf-preview_0.1.0-alpha.279_windows-x64.zip';Id=936756374;Sha='3b4cb38ad6c9ae3e64c6ef2e68b384e6ebbbb391d218fc0df3fa46a18489eae8';Bytes=24329343;Target='baseline.zip'},
        @{Name='ocf-preview_0.1.0-alpha.279_windows-x64-setup.exe';Id=936760813;Sha='e144dae989ee03a3bbd6d9865b0b9bf7b2be1ba44aa5473cb2aa4a25e1ea5f1f';Bytes=21327268;Target='baseline.exe'},
        @{Name='ocf-preview_0.1.0-alpha.279_windows-x64-setup.exe.sha256';Id=936760998;Sha='012ff0e0b2982b9dd89726f424e20eff8932ba17000be7ce7d0c1a60e923dd79';Bytes=117;Target='baseline.sha256'})},
    @{Tag='v0.1.0-alpha.283';Source='ae98066d23b273a841223ca1f882956f60494270';Id=497377556;Assets=@(
        @{Name='ocf-preview_0.1.0-alpha.283_windows-x64.zip';Id=940929524;Sha='d70d05620daa6c0c71f62f3d823afbc068fc760c0620759377b04aab1b722e58';Bytes=24340035;Target='candidate.zip'},
        @{Name='ocf-preview_0.1.0-alpha.283_windows-x64-setup.exe';Id=940934987;Sha='242dab8a70d7157e420660eebe14afd6f2343183304ad8aea3a5ef1d823ccac3';Bytes=21351157;Target='candidate.exe'},
        @{Name='ocf-preview_0.1.0-alpha.283_windows-x64-setup.exe.sha256';Id=940935246;Sha='079d0df970b3db7c34cdb4afd66fc13db500c87bac037a9997aa91e599599474';Bytes=117;Target='candidate.sha256'})}
)
foreach($expected in $releases){
    $tag=$expected.Tag
    $ref=gh api "repos/$env:GITHUB_REPOSITORY/git/ref/tags/$tag" | ConvertFrom-Json
    if($LASTEXITCODE -ne 0){throw 'Exact tag unavailable.'}
    $object=$ref.object
    if($object.type -ceq 'tag'){
        $annotated=gh api "repos/$env:GITHUB_REPOSITORY/git/tags/$($object.sha)" | ConvertFrom-Json
        if($LASTEXITCODE -ne 0){throw 'Annotated tag unavailable.'}
        $object=$annotated.object
    }
    if($object.type -cne 'commit' -or $object.sha -cne $expected.Source){throw 'Exact public tag source mismatch.'}
    $release=gh api "repos/$env:GITHUB_REPOSITORY/releases/tags/$tag" | ConvertFrom-Json
    if($LASTEXITCODE -ne 0 -or $release.id -ne $expected.Id -or $release.draft -or !$release.published_at -or $release.tag_name -cne $tag){throw 'Public release identity mismatch.'}
    foreach($assetPin in $expected.Assets){
        $asset=@($release.assets | Where-Object name -CEQ $assetPin.Name)
        $url="https://github.com/$env:GITHUB_REPOSITORY/releases/download/$tag/$($assetPin.Name)"
        if($asset.Count -ne 1 -or $asset[0].id -ne $assetPin.Id -or $asset[0].state -cne 'uploaded' -or $asset[0].size -ne $assetPin.Bytes -or
            $asset[0].digest -cne "sha256:$($assetPin.Sha)" -or $asset[0].browser_download_url -cne $url){throw 'Pinned public asset identity mismatch.'}
        $target=Join-Path $Work $assetPin.Target
        curl.exe --fail --location --silent --show-error --output $target $url
        if($LASTEXITCODE -ne 0 -or (Get-Item -LiteralPath $target).Length -ne $assetPin.Bytes -or
            (Get-FileHash -LiteralPath $target).Hash.ToLowerInvariant() -cne $assetPin.Sha){throw 'Exact public asset bytes mismatch.'}
        Write-Output "Verified public asset $($assetPin.Id) $($assetPin.Name) SHA-256 $($assetPin.Sha)."
    }
    $setup=$expected.Assets[1]; $sidecar=$expected.Assets[2]
    $parts=(Get-Content -Raw -LiteralPath (Join-Path $Work $sidecar.Target)).Trim() -split '\s+'
    if($parts.Count -ne 2 -or $parts[0].ToLowerInvariant() -cne $setup.Sha -or $parts[1].TrimStart('*') -cne $setup.Name){throw 'Published Setup sidecar does not agree with pinned asset.'}
}
if($Mode -ceq 'copy-handoff'){
    # The ordinary app checks the live public releases inventory. Do not redirect,
    # intercept, add a fake response or accept a later release as this proof.
    $inventory=gh api "repos/$env:GITHUB_REPOSITORY/releases?per_page=10" | ConvertFrom-Json
    if($LASTEXITCODE -ne 0){throw 'Public current inventory unavailable.'}
    $latest=@($inventory | Where-Object { !$_.draft -and $_.published_at -and $_.tag_name -cmatch '^v0\.1\.0-alpha\.[1-9][0-9]*$' } | Sort-Object { [int]($_.tag_name.Split('.')[-1]) } -Descending)[0]
    if($latest.tag_name -cne 'v0.1.0-alpha.283'){throw 'Pinned public updater offer changed; refresh the exact target instead of testing another version.'}
}
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'probe.ps1'),(Join-Path $PSScriptRoot 'accessibility.cs') -Destination $Work
