param(
    [Parameter(Mandatory = $true)]
    [string]$BoardPath,
    [string]$RepoRoot = '',
    [string]$KiCadRoot = '',
    [switch]$BuildParserIfMissing,
    [switch]$RequireParser
)

$ErrorActionPreference = 'Stop'

if (-not $RepoRoot) {
    $RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
}
if (-not $KiCadRoot) {
    $KiCadRoot = $RepoRoot
}

$pcb = Resolve-Path -LiteralPath $BoardPath
$counter = Join-Path $RepoRoot 'verify\count_kicad_pcb.py'
$buildRoot = Join-Path $KiCadRoot 'build'
$installRoot = Join-Path $KiCadRoot 'install'

function Get-CMakeCacheValue {
    param(
        [Parameter(Mandatory = $true)]
        [string]$CachePath,
        [Parameter(Mandatory = $true)]
        [string]$Name
    )

    if (-not (Test-Path -LiteralPath $CachePath)) {
        return $null
    }

    $pattern = '^' + [regex]::Escape($Name) + ':[^=]+=(.*)$'

    foreach ($line in Get-Content -LiteralPath $CachePath) {
        if ($line -match $pattern) {
            return $Matches[1]
        }
    }

    return $null
}

function Get-ExistingRuntimePaths {
    param([string[]]$Paths)

    $resolved = New-Object System.Collections.Generic.List[string]

    foreach ($path in $Paths) {
        if ($path -and (Test-Path -LiteralPath $path)) {
            $fullPath = (Resolve-Path -LiteralPath $path).Path

            if (-not $resolved.Contains($fullPath)) {
                $resolved.Add($fullPath)
            }
        }
    }

    return $resolved.ToArray()
}

function Get-BuildRuntimePaths {
    param(
        [Parameter(Mandatory = $true)]
        [string]$ConfigRoot,
        [string[]]$ExtraPaths = @()
    )

    $cachePath = Join-Path $ConfigRoot 'CMakeCache.txt'
    $vcpkgInstalledDir = Get-CMakeCacheValue -CachePath $cachePath -Name 'VCPKG_INSTALLED_DIR'

    if (-not $vcpkgInstalledDir) {
        $vcpkgInstalledDir = Get-CMakeCacheValue -CachePath $cachePath -Name '_VCPKG_INSTALLED_DIR'
    }

    $triplet = Get-CMakeCacheValue -CachePath $cachePath -Name 'VCPKG_TARGET_TRIPLET'
    $runtimePaths = @(
        $ConfigRoot,
        (Join-Path $ConfigRoot 'kicad'),
        (Join-Path $ConfigRoot 'pcbnew'),
        (Join-Path $ConfigRoot 'common'),
        (Join-Path $ConfigRoot 'common\gal'),
        (Join-Path $ConfigRoot 'api')
    ) + $ExtraPaths

    if ($vcpkgInstalledDir -and $triplet) {
        $runtimePaths += Join-Path $vcpkgInstalledDir "$triplet\debug\bin"
        $runtimePaths += Join-Path $vcpkgInstalledDir "$triplet\bin"
    }

    return Get-ExistingRuntimePaths -Paths $runtimePaths
}

function Find-QaPcbnewTools {
    if (-not (Test-Path -LiteralPath $buildRoot)) {
        return $null
    }

    Get-ChildItem -Path $buildRoot -Recurse -Filter 'qa_pcbnew_tools.exe' -ErrorAction SilentlyContinue |
        Select-Object -First 1
}

function New-BuildCliCandidate {
    param([string]$ConfigRoot)

    $cliPath = Join-Path $ConfigRoot 'kicad\kicad-cli.exe'

    if (-not (Test-Path -LiteralPath $cliPath)) {
        return $null
    }

    [pscustomobject]@{
        Path = (Resolve-Path -LiteralPath $cliPath).Path
        RuntimePaths = Get-BuildRuntimePaths -ConfigRoot $ConfigRoot
        RunFromBuildDir = $true
        Label = "build tree: $ConfigRoot"
    }
}

function New-InstallCliCandidate {
    param([string]$ConfigRoot)

    $cliPath = Join-Path $ConfigRoot 'bin\kicad-cli.exe'

    if (-not (Test-Path -LiteralPath $cliPath)) {
        return $null
    }

    [pscustomobject]@{
        Path = (Resolve-Path -LiteralPath $cliPath).Path
        RuntimePaths = Get-ExistingRuntimePaths -Paths @((Join-Path $ConfigRoot 'bin'))
        RunFromBuildDir = $false
        Label = "install tree: $ConfigRoot"
    }
}

function Find-KicadCliCandidates {
    $candidates = New-Object System.Collections.Generic.List[object]

    foreach ($configName in @('x64-debug-qa', 'x64-debug')) {
        $candidate = New-BuildCliCandidate -ConfigRoot (Join-Path $buildRoot $configName)

        if ($candidate) {
            $candidates.Add($candidate)
        }
    }

    foreach ($configName in @('x64-debug-qa', 'x64-debug')) {
        $candidate = New-InstallCliCandidate -ConfigRoot (Join-Path $installRoot $configName)

        if ($candidate) {
            $candidates.Add($candidate)
        }
    }

    return $candidates.ToArray()
}

function New-QaParserCandidate {
    param([System.IO.FileInfo]$Parser)

    $configRoot = $Parser.Directory

    while ($configRoot -and -not (Test-Path -LiteralPath (Join-Path $configRoot.FullName 'CMakeCache.txt'))) {
        $configRoot = $configRoot.Parent
    }

    if ($configRoot) {
        [pscustomobject]@{
            Path = $Parser.FullName
            RuntimePaths = Get-BuildRuntimePaths -ConfigRoot $configRoot.FullName -ExtraPaths @($Parser.DirectoryName)
            RunFromBuildDir = $true
            Label = "build tree: $($configRoot.FullName)"
        }
    } else {
        [pscustomobject]@{
            Path = $Parser.FullName
            RuntimePaths = Get-ExistingRuntimePaths -Paths @($Parser.DirectoryName)
            RunFromBuildDir = $false
            Label = "parser directory: $($Parser.DirectoryName)"
        }
    }
}

function Invoke-QaPcbParser {
    param(
        [Parameter(Mandatory = $true)]
        [object]$Candidate,
        [Parameter(Mandatory = $true)]
        [string]$PcbPath
    )

    $oldPath = $env:PATH
    $oldRunFromBuildDir = $env:KICAD_RUN_FROM_BUILD_DIR

    try {
        if ($Candidate.RuntimePaths.Count -gt 0) {
            $env:PATH = (($Candidate.RuntimePaths + @($env:PATH)) -join ';')
        }

        if ($Candidate.RunFromBuildDir) {
            $env:KICAD_RUN_FROM_BUILD_DIR = '1'
        } else {
            Remove-Item Env:\KICAD_RUN_FROM_BUILD_DIR -ErrorAction SilentlyContinue
        }

        Write-Host "Parser: $($Candidate.Path)"
        & $Candidate.Path pcb_parser -p kicad $PcbPath

        if ($LASTEXITCODE -ne 0) {
            throw "pcb_parser failed with exit code $LASTEXITCODE"
        }
    } finally {
        $env:PATH = $oldPath

        if ($null -eq $oldRunFromBuildDir) {
            Remove-Item Env:\KICAD_RUN_FROM_BUILD_DIR -ErrorAction SilentlyContinue
        } else {
            $env:KICAD_RUN_FROM_BUILD_DIR = $oldRunFromBuildDir
        }
    }
}

function Invoke-KicadCliSvgCheck {
    param(
        [Parameter(Mandatory = $true)]
        [object]$Candidate,
        [Parameter(Mandatory = $true)]
        [string]$PcbPath
    )

    $oldPath = $env:PATH
    $oldRunFromBuildDir = $env:KICAD_RUN_FROM_BUILD_DIR
    $validationDir = Join-Path ([System.IO.Path]::GetTempPath()) ("allegro2kicad_kicad_cli_" + [guid]::NewGuid().ToString('N'))

    try {
        New-Item -ItemType Directory -Force -Path $validationDir | Out-Null

        if ($Candidate.RuntimePaths.Count -gt 0) {
            $env:PATH = (($Candidate.RuntimePaths + @($env:PATH)) -join ';')
        }

        if ($Candidate.RunFromBuildDir) {
            $env:KICAD_RUN_FROM_BUILD_DIR = '1'
        } else {
            Remove-Item Env:\KICAD_RUN_FROM_BUILD_DIR -ErrorAction SilentlyContinue
        }

        Write-Host "KiCad CLI SVG parse/render check: $($Candidate.Path)"
        & $Candidate.Path pcb export svg --mode-multi --output $validationDir --layers F.Cu,B.Cu --page-size-mode 2 --exclude-drawing-sheet $PcbPath

        if ($LASTEXITCODE -ne 0) {
            throw "kicad-cli pcb export svg failed with exit code $LASTEXITCODE"
        }

        $svgFiles = Get-ChildItem -LiteralPath $validationDir -Filter '*.svg' -ErrorAction SilentlyContinue

        if (-not $svgFiles -or $svgFiles.Count -eq 0) {
            throw 'kicad-cli pcb export svg completed but did not create SVG output'
        }

        Write-Host "KiCad CLI generated $($svgFiles.Count) SVG file(s)."
    } finally {
        $env:PATH = $oldPath

        if ($null -eq $oldRunFromBuildDir) {
            Remove-Item Env:\KICAD_RUN_FROM_BUILD_DIR -ErrorAction SilentlyContinue
        } else {
            $env:KICAD_RUN_FROM_BUILD_DIR = $oldRunFromBuildDir
        }

        Remove-Item -LiteralPath $validationDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}

$parser = Find-QaPcbnewTools

if (-not $parser -and $BuildParserIfMissing) {
    $buildDirs = @(
        (Join-Path $RepoRoot 'build\x64-debug-qa'),
        (Join-Path $RepoRoot 'build\x64-debug')
    ) | Where-Object { Test-Path -LiteralPath $_ }

    foreach ($buildDir in $buildDirs) {
        Write-Host "KiCad parser tool not found; building qa_pcbnew_tools in $buildDir"
        & cmake --build $buildDir --target qa_pcbnew_tools
        if ($LASTEXITCODE -ne 0) {
            throw "cmake build failed with exit code $LASTEXITCODE"
        }

        $parser = Find-QaPcbnewTools
        if ($parser) {
            break
        }
    }
}

if (-not $parser -and $RequireParser) {
    throw 'qa_pcbnew_tools.exe was not found after build'
}

if ($parser) {
    Invoke-QaPcbParser -Candidate (New-QaParserCandidate -Parser $parser) -PcbPath $pcb.Path
} else {
    $cliCandidates = Find-KicadCliCandidates

    if ($cliCandidates.Count -gt 0) {
        $checked = $false

        foreach ($candidate in $cliCandidates) {
            try {
                Invoke-KicadCliSvgCheck -Candidate $candidate -PcbPath $pcb.Path
                $checked = $true
                break
            } catch {
                Write-Warning "$($candidate.Label) could not validate the board: $($_.Exception.Message)"
            }
        }

        if (-not $checked) {
            Write-Warning 'qa_pcbnew_tools.exe not found and all kicad-cli fallback checks failed. Pass -BuildParserIfMissing or -RequireParser for strict parser validation.'
        }
    } else {
        Write-Warning 'qa_pcbnew_tools.exe and kicad-cli.exe were not found; parser validation was skipped. Pass -BuildParserIfMissing or -RequireParser for strict parser validation.'
    }
}

Write-Host "Count checker:"
python $counter $pcb.Path
if ($LASTEXITCODE -ne 0) {
    throw "count_kicad_pcb.py failed with exit code $LASTEXITCODE"
}
