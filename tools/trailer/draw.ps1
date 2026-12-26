# Draws the trailer's words, opening, end card and transitions as transparent pictures, in the style of the loading screen.
#   draw.ps1 -Out <folder> [-Only words,light,tunnel,shatter,star,end] [-Tall]
# shatter breaks the picture <Out>\broken.png (tall_broken.png), the last one before the cut; cut.ps1 puts it there.
# Needs lune and Chrome; both run hidden and only on this computer.
param([string]$Out, [string[]]$Only = @('words', 'light', 'tunnel', 'star', 'end'), [switch]$Tall, [int]$Port = 0)
$ErrorActionPreference = 'Stop'
$repo = Split-Path (Split-Path $PSScriptRoot)
if (-not $Port) { $Port = Get-Random -Minimum 20000 -Maximum 40000 }
New-Item -ItemType Directory -Force $Out | Out-Null
$Out = (Resolve-Path $Out).Path.Replace('\', '/')
$chrome = "$env:ProgramFiles\Google\Chrome\Application\chrome.exe"
$profile_ = Join-Path ([IO.Path]::GetTempPath()) "trailer_draw_$Port"
$server = Start-Process lune -ArgumentList 'run', 'tools/trailer/draw/serve', "`"$Out`"", $Port -WorkingDirectory $repo -PassThru -WindowStyle Hidden
$null = $server.Handle # keeps the exit code readable
Start-Sleep 1
$url = "http://127.0.0.1:$Port/page.html?only=$($Only -join ',')&tall=$([int][bool]$Tall)"
$browser = Start-Process $chrome -ArgumentList '--headless=new', '--no-first-run', '--disable-background-timer-throttling', "--user-data-dir=`"$profile_`"", "`"$url`"" -PassThru -WindowStyle Hidden
try {
	if (-not $server.WaitForExit(900000)) { throw 'drawing took too long' }
	if ($server.ExitCode) { throw 'drawing failed' }
} finally {
	if (-not $server.HasExited) { Stop-Process -Id $server.Id -Force }
	if (-not $browser.HasExited) { Stop-Process -Id $browser.Id -Force }
	Start-Sleep 1
	Remove-Item $profile_ -Recurse -Force -ErrorAction SilentlyContinue
}
"drawn: $($Only -join ', ')"
