# Windows OCR（離線、內建引擎）批次辨識掃描頁面 -> UTF-8 .txt
# 用法:
#   powershell.exe -NoProfile -ExecutionPolicy Bypass -File ocr.ps1 `
#       -InputDir <圖片資料夾> -OutputDir <輸出資料夾> [-Lang zh-Hant-TW] [-Overwrite]
param(
    [Parameter(Mandatory = $true)][string]$InputDir,
    [Parameter(Mandatory = $true)][string]$OutputDir,
    [string]$Lang = 'zh-Hant-TW',
    [switch]$Overwrite,
    [switch]$Boxes
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Runtime.WindowsRuntime
$null = [Windows.Media.Ocr.OcrEngine, Windows.Foundation, ContentType = WindowsRuntime]
$null = [Windows.Graphics.Imaging.BitmapDecoder, Windows.Foundation, ContentType = WindowsRuntime]
$null = [Windows.Globalization.Language, Windows.Foundation, ContentType = WindowsRuntime]

$asTaskGeneric = ([System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object {
        $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and
        $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1'
    })[0]

function Await($op, $type) {
    $task = $asTaskGeneric.MakeGenericMethod($type).Invoke($null, @($op))
    $task.Wait(-1) | Out-Null
    $task.Result
}

$engine = [Windows.Media.Ocr.OcrEngine]::TryCreateFromLanguage((New-Object Windows.Globalization.Language $Lang))
if (-not $engine) { throw "無法建立 OCR 引擎: $Lang" }

New-Item -ItemType Directory -Force -Path $OutputDir | Out-Null

$files = @(Get-ChildItem -LiteralPath $InputDir -File |
        Where-Object { $_.Extension -match '^\.(jpg|jpeg|png)$' } |
        Sort-Object Name)
$i = 0
$verticalPages = 0
$t0 = Get-Date
foreach ($f in $files) {
    $i++
    $outPath = Join-Path $OutputDir ($f.BaseName + '.txt')
    if ((Test-Path -LiteralPath $outPath) -and -not $Overwrite) { continue }

    $fs = [System.IO.File]::OpenRead($f.FullName)
    try {
        $ras = [System.IO.WindowsRuntimeStreamExtensions]::AsRandomAccessStream($fs)
        $decoder = Await ([Windows.Graphics.Imaging.BitmapDecoder]::CreateAsync($ras)) ([Windows.Graphics.Imaging.BitmapDecoder])
        $bitmap = Await ($decoder.GetSoftwareBitmapAsync()) ([Windows.Graphics.Imaging.SoftwareBitmap])
        $result = Await ($engine.RecognizeAsync($bitmap)) ([Windows.Media.Ocr.OcrResult])
        $items = @(foreach ($line in $result.Lines) {
                $ws = @($line.Words)
                if ($ws.Count -eq 0) { continue }
                $xs = @($ws | ForEach-Object { $_.BoundingRect.X })
                $ys = @($ws | ForEach-Object { $_.BoundingRect.Y })
                $xe = @($ws | ForEach-Object { $_.BoundingRect.X + $_.BoundingRect.Width })
                $ye = @($ws | ForEach-Object { $_.BoundingRect.Y + $_.BoundingRect.Height })
                [pscustomobject]@{
                    Text = $line.Text
                    MinX = ($xs | Measure-Object -Minimum).Minimum
                    MaxX = ($xe | Measure-Object -Maximum).Maximum
                    MinY = ($ys | Measure-Object -Minimum).Minimum
                    MaxY = ($ye | Measure-Object -Maximum).Maximum
                }
            })

        # 直排頁面（如牌卡書）：每條 OCR「行」其實是一個直行，需依 X 由右至左排序
        $vertical = $false
        if ($items.Count -gt 3) {
            $ratios = @($items | ForEach-Object {
                    $h = $_.MaxY - $_.MinY
                    $w = [math]::Max(1.0, ($_.MaxX - $_.MinX))
                    $h / $w
                })
            $sorted = @($ratios | Sort-Object)
            $median = $sorted[[int]($sorted.Count / 2)]
            $vertical = $median -gt 2
        }
        if ($vertical) {
            $items = @($items | Sort-Object -Property @{ Expression = { $_.MaxX }; Descending = $true },
                @{ Expression = { $_.MinY }; Descending = $false })
        }
        $lines = @($items | ForEach-Object { $_.Text })
        Set-Content -LiteralPath $outPath -Value ($lines -join "`n") -Encoding UTF8
        if ($vertical) { $verticalPages++ }

        if ($Boxes) {
            $rows = @(foreach ($it in $items) {
                    [pscustomobject]@{
                        t = $it.Text; x = [int]$it.MinX; y = [int]$it.MinY
                        w = [int]($it.MaxX - $it.MinX); h = [int]($it.MaxY - $it.MinY)
                    }
                })
            $jsonPath = Join-Path $OutputDir ($f.BaseName + '.json')
            $rows | ConvertTo-Json -Compress -Depth 4 | Set-Content -LiteralPath $jsonPath -Encoding UTF8
        }
    }
    finally {
        $fs.Dispose()
    }

    if ($i % 20 -eq 0) {
        Write-Host ("  {0}/{1}  {2:mm\:ss}" -f $i, $files.Count, ((Get-Date) - $t0))
    }
}
Write-Host ("完成 {0} 頁 -> {1}  ({2:mm\:ss})" -f $i, $OutputDir, ((Get-Date) - $t0))
