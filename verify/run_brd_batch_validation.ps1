param(
    [ValidateSet('KiCad', 'Cadence', 'All')]
    [string]$Scope = 'All',
    [switch]$RequireParser,
    [switch]$ListOnly,
    [switch]$RunDbDoctor,
    [string]$SourcePath = '',
    [string]$OutputRoot = '',
    [int]$Limit = 0,
    [int]$ExportTimeoutSeconds = 14400,
    [string]$KiCadRoot = '',
    [string]$AllegroExe = 'D:\Cadence\SPB_23.1\tools\bin\allegro.exe',
    [string]$DbDoctorExe = 'D:\Cadence\SPB_23.1\tools\bin\dbdoctor.exe'
)

$ErrorActionPreference = 'Stop'

$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
if (-not $KiCadRoot) {
    $KiCadRoot = $RepoRoot
}
if ([string]::IsNullOrWhiteSpace($OutputRoot)) {
    $OutputRoot = Join-Path $RepoRoot 'build\allegro2kicad-batch-validation'
}
if (-not [System.IO.Path]::IsPathRooted($OutputRoot)) {
    $OutputRoot = Join-Path $RepoRoot $OutputRoot
}
$OutputRoot = [System.IO.Path]::GetFullPath($OutputRoot)

function ConvertTo-StableId {
    param([string]$Text)

    $sha1 = [System.Security.Cryptography.SHA1]::Create()
    try {
        $bytes = [System.Text.Encoding]::UTF8.GetBytes($Text.ToLowerInvariant())
        $hash = $sha1.ComputeHash($bytes)
        return -join ($hash | ForEach-Object { $_.ToString('x2') })
    } finally {
        $sha1.Dispose()
    }
}

function ConvertTo-SkillPath {
    param([string]$Path)
    return $Path.Replace('\', '/').Replace('"', '\"')
}

function Write-JsonFile {
    param(
        [string]$Path,
        [object]$Value
    )

    $directory = Split-Path -Parent $Path
    if (-not (Test-Path -LiteralPath $directory)) {
        New-Item -ItemType Directory -Force -Path $directory | Out-Null
    }
    $json = $Value | ConvertTo-Json -Depth 8
    $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText($Path, $json, $utf8NoBom)
}

function Write-Utf8NoBomFile {
    param(
        [string]$Path,
        [string]$Value
    )

    $directory = Split-Path -Parent $Path
    if (-not (Test-Path -LiteralPath $directory)) {
        New-Item -ItemType Directory -Force -Path $directory | Out-Null
    }
    $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText($Path, $Value, $utf8NoBom)
}

function Get-BrdFilesFromRoot {
    param(
        [string]$Bucket,
        [string]$RootPath
    )

    if (-not (Test-Path -LiteralPath $RootPath)) {
        return @()
    }

    Get-ChildItem -LiteralPath $RootPath -Recurse -Filter *.brd -File -ErrorAction SilentlyContinue |
        ForEach-Object {
            [pscustomobject]@{
                bucket = $Bucket
                sourcePath = $_.FullName
                name = $_.Name
                id = ConvertTo-StableId $_.FullName
            }
        }
}

function Get-DiscoveredBoards {
    param([string]$RequestedScope)

    if (-not [string]::IsNullOrWhiteSpace($SourcePath)) {
        $resolvedSource = (Resolve-Path -LiteralPath $SourcePath).Path
        return @([pscustomobject]@{
            bucket = 'Manual'
            sourcePath = $resolvedSource
            name = [System.IO.Path]::GetFileName($resolvedSource)
            id = ConvertTo-StableId $resolvedSource
        })
    }

    $items = @()

    if ($RequestedScope -eq 'KiCad' -or $RequestedScope -eq 'All') {
        $items += Get-BrdFilesFromRoot 'KiCad' (Join-Path $KiCadRoot 'qa\data\pcbnew\plugins\allegro\boards')
        $items += Get-BrdFilesFromRoot 'KiCad' (Join-Path $KiCadRoot 'qa\data\fuzz\pcb\allegro')
    }

    if ($RequestedScope -eq 'Cadence' -or $RequestedScope -eq 'All') {
        $cadenceRoots = @(
            'D:\Cadence\SPB_23.1',
            'D:\Cadence\SPB_24.1',
            'D:\Cadence\SPB_22.1',
            'D:\Cadence\SPB_17.4',
            'D:\Cadence\SPB_17.2',
            'D:\Cadence\Cadence\SPB_16.6',
            'D:\Cadence\Spb_data'
        )
        foreach ($root in $cadenceRoots) {
            $items += Get-BrdFilesFromRoot 'Cadence' $root
        }
    }

    $seen = @{}
    $unique = @()
    foreach ($item in $items) {
        $key = $item.sourcePath.ToLowerInvariant()
        if (-not $seen.ContainsKey($key)) {
            $seen[$key] = $true
            $unique += $item
        }
    }

    if ($Limit -gt 0) {
        $unique = @($unique | Select-Object -First $Limit)
    }

    return @($unique)
}

function New-Summary {
    param(
        [array]$Boards,
        [array]$Results
    )

    [pscustomobject]@{
        scope = $Scope
        discovered = $Boards.Count
        attempted = @($Results | Where-Object { $_.attempted }).Count
        exported = @($Results | Where-Object { $_.exported }).Count
        parserPassed = @($Results | Where-Object { $_.parserPassed }).Count
        comparisonPassed = @($Results | Where-Object { $_.comparisonPassed }).Count
        failed = @($Results | Where-Object { $_.status -eq 'failed' }).Count
        sourceOpenFailed = @($Results | Where-Object { $_.failedStage -eq 'source-open' }).Count
        exportTimedOut = @($Results | Where-Object { $_.failedStage -eq 'export-timeout' }).Count
        exportFailed = @($Results | Where-Object { $_.failedStage -eq 'export' }).Count
        parserFailed = @($Results | Where-Object { $_.failedStage -eq 'parser' }).Count
        countFailed = @($Results | Where-Object { $_.failedStage -eq 'count' }).Count
        compareFailed = @($Results | Where-Object { $_.failedStage -eq 'compare' }).Count
        exceptionFailed = @($Results | Where-Object { $_.failedStage -eq 'exception' }).Count
        listOnly = [bool]$ListOnly
        generatedAt = (Get-Date).ToString('o')
    }
}

function Write-BatchState {
    param(
        [array]$Boards,
        [array]$Results
    )

    Write-JsonFile (Join-Path $OutputRoot 'manifest.json') ([pscustomobject]@{
        scope = $Scope
        repoRoot = $RepoRoot
        boards = @($Boards)
    })
    Write-JsonFile (Join-Path $OutputRoot 'summary.json') (New-Summary $Boards $Results)
    Write-JsonFile (Join-Path $OutputRoot 'results.json') ([pscustomobject]@{
        scope = $Scope
        results = @($Results)
    })
}

function Write-AllegroBatchScripts {
    param(
        [string]$BoardPath,
        [string]$RunDirectory
    )

    $skillPath = ConvertTo-SkillPath (Join-Path $RepoRoot 'skill\allegro2kicad.il')
    $boardSkillPath = ConvertTo-SkillPath $BoardPath
    $progressSkillPath = ConvertTo-SkillPath (Join-Path $RunDirectory 'a2k_export_debug.stage')
    $ilPath = Join-Path $RunDirectory 'run_export.il'
    $scrPath = Join-Path $RunDirectory 'run_export.scr'

    $il = @"
load("$skillPath")

procedure(a2k_run_batch_export()
  let((board opened)
    board = "$boardSkillPath"
    unless(fboundp('axlOpenDesignForBatch)
      error("axlOpenDesignForBatch is not available in this Allegro session")
    )
    opened = axlOpenDesignForBatch(board "wf")
    unless(opened
      error(sprintf(nil "Failed to open board %s" board))
    )
    a2k_source_board_path = board
    a2k_debug_progress_path = "$progressSkillPath"
    allegro2kicad_export()
  )
)

a2k_batch_result = errset(a2k_run_batch_export() t)
if(a2k_batch_result then exit(0) else exit(1))
"@

    $scr = @"
set noconfirm
skill load "$($ilPath.Replace('\', '/'))"
quit
"@

    Set-Content -LiteralPath $ilPath -Value $il -Encoding ASCII
    Set-Content -LiteralPath $scrPath -Value $scr -Encoding ASCII
    return [pscustomobject]@{
        ilPath = $ilPath
        scrPath = $scrPath
    }
}

function Invoke-And-Capture {
    param(
        [string]$LogPath,
        [scriptblock]$Script
    )

    $oldErrorActionPreference = $ErrorActionPreference
    try {
        $ErrorActionPreference = 'Continue'
        $output = & $Script 2>&1
        $exitCode = if ($null -eq $global:LASTEXITCODE) { 0 } else { $global:LASTEXITCODE }
        $outputText = $output | Out-String
        $outputText | Set-Content -LiteralPath $LogPath -Encoding UTF8
        return [pscustomobject]@{
            exitCode = $exitCode
            output = $outputText
        }
    } finally {
        $ErrorActionPreference = $oldErrorActionPreference
    }
}

function Get-FirstErrorLine {
    param([string[]]$Paths)

    foreach ($path in $Paths) {
        if (Test-Path -LiteralPath $path) {
            $line = Get-Content -LiteralPath $path -ErrorAction SilentlyContinue |
                Where-Object { $_ -match 'ERROR|Error|unable to open design|Failed to open' } |
                Select-Object -First 1
            if ($line) {
                return $line.Trim()
            }
        }
    }
    return ''
}

function Test-JournalEnded {
    param([string]$Path)

    if (-not (Test-Path -LiteralPath $Path)) {
        return $false
    }
    return [bool](Select-String -LiteralPath $Path -Pattern 'Journal end' -Quiet)
}

function Wait-ForExportFiles {
    param(
        [string[]]$Paths,
        [string]$JournalPath,
        [int]$TimeoutSeconds = 1800
    )

    $deadline = (Get-Date).AddSeconds($TimeoutSeconds)
    while ((Get-Date) -lt $deadline) {
        $missing = @($Paths | Where-Object { -not (Test-Path -LiteralPath $_) })
        if ($missing.Count -eq 0) {
            return $true
        }
        if (Test-JournalEnded $JournalPath) {
            return $false
        }
        Start-Sleep -Seconds 1
    }
    return $false
}

function Get-CadenceRootFromAllegro {
    param([string]$ExePath)

    $binDir = Split-Path -Parent (Resolve-Path -LiteralPath $ExePath).Path
    $toolsDir = Split-Path -Parent $binDir
    return (Split-Path -Parent $toolsDir)
}

function Invoke-WithCadenceEnvironment {
    param(
        [string]$CadenceRoot,
        [scriptblock]$Script
    )

    $oldCdsRoot = $env:CDSROOT
    $oldOaPluginPath = $env:OA_PLUGIN_PATH
    $oldPath = $env:PATH

    $cadencePathPrefix = @(
        (Join-Path $CadenceRoot 'tools\bin'),
        (Join-Path $CadenceRoot 'tools\pcb\bin'),
        (Join-Path $CadenceRoot 'tools\libutil\bin'),
        (Join-Path $CadenceRoot 'openaccess\bin\win32\opt')
    ) | Where-Object { Test-Path -LiteralPath $_ }

    $nonCadencePath = @($oldPath -split ';' | Where-Object {
        $_ -and ($_ -notmatch '\\Cadence\\.*SPB[_0-9.]*\\') -and ($_ -notmatch '\\Cadence\\Cadence\\SPB[_0-9.]*\\')
    })

    try {
        $env:CDSROOT = $CadenceRoot
        $oaPluginPath = Join-Path $CadenceRoot 'share\oaPlugIns'
        if (Test-Path -LiteralPath $oaPluginPath) {
            $env:OA_PLUGIN_PATH = $oaPluginPath
        }
        $env:PATH = (($cadencePathPrefix + $nonCadencePath) -join ';')
        & $Script
    } finally {
        $env:CDSROOT = $oldCdsRoot
        $env:OA_PLUGIN_PATH = $oldOaPluginPath
        $env:PATH = $oldPath
    }
}

function Stop-AllegroProcessesForScript {
    param([string]$ScriptPath)

    $escaped = [WildcardPattern]::Escape($ScriptPath)
    $targets = @(Get-CimInstance Win32_Process -Filter "name = 'allegro.exe'" | Where-Object {
        $_.CommandLine -like "*$escaped*"
    })
    foreach ($target in $targets) {
        Stop-Process -Id $target.ProcessId -Force
    }
    return $targets.Count
}

function Invoke-BoardValidation {
    param([object]$Board)

    $boardWorkDir = Join-Path (Join-Path $OutputRoot 'boards') $Board.id
    New-Item -ItemType Directory -Force -Path $boardWorkDir | Out-Null

    $copiedBoard = Join-Path $boardWorkDir $Board.name
    Copy-Item -LiteralPath $Board.sourcePath -Destination $copiedBoard -Force

    $boardName = [System.IO.Path]::GetFileNameWithoutExtension($Board.name)
    $exportDir = Join-Path $boardWorkDir ($boardName + '_kicad')
    $pcbPath = Join-Path $exportDir ($boardName + '.kicad_pcb')
    $reportPath = Join-Path $exportDir ($boardName + '_export_report.txt')
    $countsPath = Join-Path $boardWorkDir 'kicad_counts.json'
    $comparePath = Join-Path $boardWorkDir 'compare_counts.json'
    $singleValidation = Join-Path $RepoRoot 'verify\run_export_validation.ps1'
    $counter = Join-Path $RepoRoot 'verify\count_kicad_pcb.py'
    $comparator = Join-Path $RepoRoot 'verify\compare_export_counts.py'

    $result = [ordered]@{
        id = $Board.id
        bucket = $Board.bucket
        sourcePath = $Board.sourcePath
        copiedBoard = $copiedBoard
        pcbPath = $pcbPath
        reportPath = $reportPath
        attempted = $true
        exported = $false
        parserPassed = $false
        comparisonPassed = $false
        status = 'failed'
        failedStage = ''
        error = ''
        dbDoctorRan = $false
        dbDoctorPassed = $false
        dbDoctorError = ''
        timedOutProcessesStopped = 0
    }

    try {
        if (Test-Path -LiteralPath $exportDir) {
            $resolvedExportDir = (Resolve-Path -LiteralPath $exportDir).Path
            $resolvedWorkDir = (Resolve-Path -LiteralPath $boardWorkDir).Path
            if (-not $resolvedExportDir.StartsWith($resolvedWorkDir, [System.StringComparison]::OrdinalIgnoreCase)) {
                throw "Refusing to remove export directory outside board work dir: $resolvedExportDir"
            }
            Remove-Item -LiteralPath $resolvedExportDir -Recurse -Force
        }
        $cadenceRoot = Get-CadenceRootFromAllegro $AllegroExe
        if ($RunDbDoctor) {
            if (-not (Test-Path -LiteralPath $DbDoctorExe)) {
                throw "DB Doctor executable not found: $DbDoctorExe"
            }
            $result.dbDoctorRan = $true
            $dbDoctorLog = Join-Path $boardWorkDir 'dbdoctor.log'
            $dbDoctorRun = Invoke-And-Capture $dbDoctorLog {
                Invoke-WithCadenceEnvironment $cadenceRoot {
                    & $DbDoctorExe -no_backup -no_dbcheck $copiedBoard
                }
            }
            if ($dbDoctorRun.exitCode -ne 0) {
                $result.dbDoctorError = "DB Doctor failed with exit code $($dbDoctorRun.exitCode)"
            } else {
                $result.dbDoctorPassed = $true
            }
        }
        $scripts = Write-AllegroBatchScripts $copiedBoard $boardWorkDir
        $allegroLog = Join-Path $boardWorkDir 'allegro.log'
        $journalPath = Join-Path $boardWorkDir 'allegro.jrl'
        if (Test-Path -LiteralPath $journalPath) {
            Remove-Item -LiteralPath $journalPath -Force
        }
        $allegroRun = Invoke-And-Capture $allegroLog {
            Push-Location $boardWorkDir
            try {
                Invoke-WithCadenceEnvironment $cadenceRoot {
                    & $AllegroExe -expert -p . -nographic -s $scripts.scrPath
                }
            } finally {
                Pop-Location
            }
        }
        $exportedFilesReady = Wait-ForExportFiles -Paths @($pcbPath, $reportPath) -JournalPath $journalPath -TimeoutSeconds $ExportTimeoutSeconds
        if ($allegroRun.exitCode -ne 0 -or -not $exportedFilesReady) {
            $firstError = Get-FirstErrorLine @($journalPath, $allegroLog)
            if (-not $exportedFilesReady -and -not (Test-JournalEnded $journalPath)) {
                $result.failedStage = 'export-timeout'
                $result.error = "Timed out after $ExportTimeoutSeconds seconds waiting for KiCad output files"
                $result.timedOutProcessesStopped = Stop-AllegroProcessesForScript $scripts.scrPath
            } elseif ($firstError -match 'unable to open design|Failed to open|Design revision post') {
                $result.failedStage = 'source-open'
                $result.error = $firstError
            } else {
                $result.failedStage = 'export'
                $result.error = "Allegro export failed with exit code $($allegroRun.exitCode). $firstError"
            }
            return [pscustomobject]$result
        }
        $result.exported = $true

        $countRun = Invoke-And-Capture (Join-Path $boardWorkDir 'count.log') { & python $counter $pcbPath }
        if ($countRun.exitCode -ne 0) {
            $result.failedStage = 'count'
            $result.error = "KiCad count failed with exit code $($countRun.exitCode)"
            return [pscustomobject]$result
        }
        Write-Utf8NoBomFile $countsPath $countRun.output

        $compareRun = Invoke-And-Capture (Join-Path $boardWorkDir 'compare.log') { & python $comparator $reportPath $countsPath }
        Write-Utf8NoBomFile $comparePath $compareRun.output
        if ($compareRun.exitCode -ne 0) {
            $result.failedStage = 'compare'
            $result.error = "Count and content signature comparison failed with exit code $($compareRun.exitCode)"
            return [pscustomobject]$result
        }
        $result.comparisonPassed = $true

        if ($RequireParser) {
            $validationArgs = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $singleValidation, '-BoardPath', $pcbPath, '-RepoRoot', $RepoRoot, '-KiCadRoot', $KiCadRoot)
            $validationArgs += '-RequireParser'
            $validationLog = Join-Path $boardWorkDir 'parser_validation.log'
            $validationRun = Invoke-And-Capture $validationLog { & powershell @validationArgs }
            if ($validationRun.exitCode -ne 0) {
                $result.failedStage = 'parser'
                $result.error = "Parser validation failed with exit code $($validationRun.exitCode)"
                return [pscustomobject]$result
            }
            $result.parserPassed = $true
        }

        $result.status = 'passed'
        return [pscustomobject]$result
    } catch {
        $result.failedStage = 'exception'
        $result.error = $_.Exception.Message
        return [pscustomobject]$result
    }
}

New-Item -ItemType Directory -Force -Path $OutputRoot | Out-Null
$boards = @(Get-DiscoveredBoards $Scope)
$results = @()
Write-BatchState $boards $results

Write-Host ("discovered {0} BRD board(s) for scope {1}" -f $boards.Count, $Scope)

if ($ListOnly) {
    exit 0
}

if (-not (Test-Path -LiteralPath $AllegroExe)) {
    throw "Allegro 23.1 executable not found: $AllegroExe"
}

foreach ($board in $boards) {
    Write-Host ("validating {0}" -f $board.sourcePath)
    $results += Invoke-BoardValidation $board
    Write-BatchState $boards $results
}

$summary = New-Summary $boards $results
Write-JsonFile (Join-Path $OutputRoot 'summary.json') $summary
Write-Host ("attempted {0}, exported {1}, parser passed {2}, comparison passed {3}, failed {4}" -f $summary.attempted, $summary.exported, $summary.parserPassed, $summary.comparisonPassed, $summary.failed)

if ($summary.failed -gt 0) {
    exit 1
}

exit 0
