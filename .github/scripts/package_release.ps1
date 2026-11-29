# 打包发布用的压缩包
#
# 用法:
#   pwsh -File .github/scripts/package_release.ps1 -Version 1.86.2
#
# 前置条件: 已编译完整版与 Lite 版（x64 Release），即存在
#   Bin\x64\Release\TrafficMonitor.exe
#   Bin\x64\Release (lite)\TrafficMonitor.exe
#
# 产物（默认输出到仓库根目录的 dist\ 下）:
#   TrafficMonitorPlus_V<版本>_x64.zip         完整版（含硬件监控）
#   TrafficMonitorPlus_V<版本>_x64_Lite.zip    Lite 版（无硬件监控）

param(
    [Parameter(Mandatory = $true)][string]$Version,
    [string]$OutDir = 'dist'
)

$ErrorActionPreference = 'Stop'

$root = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$outDir = Join-Path $root $OutDir
$fullBin = Join-Path $root 'Bin\x64\Release'
$liteBin = Join-Path $root 'Bin\x64\Release (lite)'

# PawnIO 安装器（仅完整版 zip 附带；GPL-2.0，见根目录 LICENSE_PAWNIO / PAWNIO_NOTICE.txt）。
# 不把 exe 签进 git：优先用 Bin\tools\PawnIO_setup.exe（Bin/ 已被 .gitignore 忽略），
# 没有或校验失败时按固定 URL 下载并校验大小与 SHA256。
$pawnIoVersion = '2.2.0'
$pawnIoUrl = "https://github.com/namazso/PawnIO.Setup/releases/download/$pawnIoVersion/PawnIO_setup.exe"
$pawnIoSize = 3410960
$pawnIoSha256 = '1f519a22e47187f70a1379a48ca604981c4fcf694f4e65b734aaa74a9fba3032'
$pawnIoCache = Join-Path $root 'Bin\tools\PawnIO_setup.exe'

New-Item -ItemType Directory -Force -Path $outDir | Out-Null

# 按 ZIP 规范以正斜杠写入条目名（Compress-Archive / CreateFromDirectory 在 Windows 上会写成反斜杠）。
# 条目名用 Get-ChildItem -Name 取得（相对于指定目录），避免因路径形态差异（短路径/规范化）
# 导致 Substring 计算出错误的相对路径。
function New-ZipArchive {
    param(
        [Parameter(Mandatory = $true)][string]$SourceDir,
        [Parameter(Mandatory = $true)][string]$ZipPath
    )

    Add-Type -AssemblyName System.IO.Compression | Out-Null
    Add-Type -AssemblyName System.IO.Compression.FileSystem | Out-Null

    if (Test-Path $ZipPath) { Remove-Item -Force $ZipPath }

    $sourceRoot = (Resolve-Path $SourceDir).Path
    $archive = [System.IO.Compression.ZipFile]::Open($ZipPath, [System.IO.Compression.ZipArchiveMode]::Create)
    try {
        Push-Location $sourceRoot
        try {
            Get-ChildItem -Recurse -File -Name | ForEach-Object {
                $fullPath = Join-Path $sourceRoot $_
                $entryName = $_.Replace('\', '/')
                [void][System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile(
                    $archive, $fullPath, $entryName, [System.IO.Compression.CompressionLevel]::Optimal)
            }
        }
        finally {
            Pop-Location
        }
    }
    finally {
        $archive.Dispose()
    }
}

function Test-PawnIoSetup {
    param([string]$Path)
    if (-not (Test-Path $Path)) { return $false }
    if ((Get-Item $Path).Length -ne $pawnIoSize) { return $false }
    return (Get-FileHash $Path -Algorithm SHA256).Hash -eq $pawnIoSha256
}

# 返回可用的 PawnIO 安装器路径；本地缓存无效且下载失败时返回 $null（调用方给出警告并继续打包）。
function Get-PawnIoSetupPath {
    if (Test-PawnIoSetup $pawnIoCache) {
        Write-Host "[package] 使用本地 PawnIO 安装器 $pawnIoCache（SHA256 校验通过）"
        return $pawnIoCache
    }

    New-Item -ItemType Directory -Force -Path (Split-Path $pawnIoCache) | Out-Null
    try {
        Write-Host "[package] 下载 PawnIO $pawnIoVersion 安装器：$pawnIoUrl"
        Invoke-WebRequest -Uri $pawnIoUrl -OutFile $pawnIoCache -UseBasicParsing
        if (Test-PawnIoSetup $pawnIoCache) {
            Write-Host "[package] PawnIO 安装器下载完成，SHA256 校验通过"
            return $pawnIoCache
        }
        Write-Warning "下载的 PawnIO_setup.exe 大小或 SHA256 与预期不符，已删除：$pawnIoCache"
        Remove-Item -Force $pawnIoCache -ErrorAction SilentlyContinue
    }
    catch {
        if (Test-Path $pawnIoCache) { Remove-Item -Force $pawnIoCache -ErrorAction SilentlyContinue }
        Write-Warning "下载 PawnIO 安装器失败：$($_.Exception.Message)"
    }
    return $null
}

function New-ReleasePackage {
    param(
        [Parameter(Mandatory = $true)][string]$Name,
        [Parameter(Mandatory = $true)][string]$BinDir,
        [switch]$WithHardwareMonitor
    )

    $exe = Join-Path $BinDir 'TrafficMonitor.exe'
    if (-not (Test-Path $exe)) {
        throw "找不到 $exe，请先编译（MSBuild.exe TrafficMonitor.sln /p:Configuration=Release /p:Platform=x64）"
    }

    $stage = Join-Path $env:TEMP ("tmp_" + $Name)
    if (Test-Path $stage) { Remove-Item -Recurse -Force $stage }
    New-Item -ItemType Directory -Force -Path $stage | Out-Null

    # 主程序与（完整版的）硬件监控相关 DLL
    Copy-Item $exe $stage
    if ($WithHardwareMonitor) {
        # 硬件监控的托管依赖（0.9.6 起有 9 个 DLL）由引用闭包自动复制到 BinDir（见 AGENTS.md 4.3），
        # 这里按 *.dll 整体收集，避免以后依赖变化时漏带。
        $dlls = @(Get-ChildItem -Path $BinDir -Filter '*.dll' -File)
        if (-not (Test-Path (Join-Path $BinDir 'OpenHardwareMonitorApi.dll')) -or $dlls.Count -eq 0) {
            throw "找不到 $BinDir 下的硬件监控 DLL，请先编译完整版"
        }
        $dlls | Copy-Item -Destination $stage

        # PawnIO 安装器与 GPL-2.0 许可证（聚合分发，见 AGENTS.md 4.4）。Lite 版不带。
        $pawnIoSetup = Get-PawnIoSetupPath
        if ($null -ne $pawnIoSetup) {
            Copy-Item $pawnIoSetup $stage
            Copy-Item (Join-Path $root 'LICENSE_PAWNIO') $stage
            Copy-Item (Join-Path $root 'PAWNIO_NOTICE.txt') $stage
        }
        else {
            Write-Warning ("完整版 zip 将缺少 PawnIO_setup.exe / LICENSE_PAWNIO！请手动下载 {0}（{1} 字节，SHA256 {2}）到 {3} 后重新打包；否则没装 PawnIO 的用户无法一键安装。" -f $pawnIoUrl, $pawnIoSize, $pawnIoSha256, $pawnIoCache)
        }
    }

    # 语言文件
    New-Item -ItemType Directory -Force -Path (Join-Path $stage 'language') | Out-Null
    Copy-Item (Join-Path $root 'TrafficMonitor\language\*.ini') (Join-Path $stage 'language')

    # 皮肤
    Copy-Item (Join-Path $root 'TrafficMonitor\skins') (Join-Path $stage 'skins') -Recurse

    # 许可证
    foreach ($file in @('LICENSE', 'LICENSE_CN')) {
        Copy-Item (Join-Path $root $file) $stage
    }

    $zip = Join-Path $outDir "$Name.zip"
    New-ZipArchive -SourceDir $stage -ZipPath $zip
    Remove-Item -Recurse -Force $stage

    Write-Host ("[package] 已生成 {0} ({1:N1} MB)" -f $zip, ((Get-Item $zip).Length / 1MB))
}

New-ReleasePackage -Name "TrafficMonitorPlus_V${Version}_x64" -BinDir $fullBin -WithHardwareMonitor
New-ReleasePackage -Name "TrafficMonitorPlus_V${Version}_x64_Lite" -BinDir $liteBin

Get-ChildItem $outDir -Filter '*.zip' | Format-Table Name, Length
