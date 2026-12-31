# Starts Hoshi, lets it check itself, and takes a picture of the screen. For the
# build machines: try.ps1 <hoshi.exe> <picture>
param([string]$Program, [string]$Picture)
$ErrorActionPreference = 'Stop'
$env:HOSHI_CHECK = Join-Path $env:TEMP 'hoshi-check.txt'
Remove-Item $env:HOSHI_CHECK -ErrorAction Ignore
$app = Start-Process $Program -PassThru
foreach ($second in 1..70) {
  Start-Sleep 1
  if ($app.HasExited) { break }
  if ((Test-Path $env:HOSHI_CHECK) -and (Select-String -Quiet '^done' $env:HOSHI_CHECK)) { break }
}
Start-Sleep 3
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
$area = [Windows.Forms.SystemInformation]::VirtualScreen
$image = [Drawing.Bitmap]::new($area.Width, $area.Height)
$pen = [Drawing.Graphics]::FromImage($image)
$pen.CopyFromScreen($area.Location, [Drawing.Point]::Empty, $area.Size)
$image.Save((Join-Path $PWD $Picture))
$alive = -not $app.HasExited
if ($alive) { Stop-Process $app -Force; $app.WaitForExit() }
if (Test-Path $env:HOSHI_CHECK) { Get-Content $env:HOSHI_CHECK }
"still running: $alive, exit code: $($app.ExitCode)"
if (-not $alive -or -not (Test-Path $env:HOSHI_CHECK) -or -not (Select-String -Quiet '^done: everything works' $env:HOSHI_CHECK)) { throw 'It does not work' }
