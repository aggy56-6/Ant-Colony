# Films scenes in the running film copy of the place, in slow motion at the highest quality, and saves one 60 fps clip each.
#   film.ps1 -Out <folder> [-Scenes clash,boss] [-Rate 0.25] [-Quality Level21]
# Needs Studio open on the copy (Workspace attribute Trailer = true) with Rojo connected, and ffmpeg.
param(
	[string]$Out,
	[string[]]$Scenes = @('crumb', 'build', 'grow', 'research', 'queen', 'march', 'clash', 'flag', 'market', 'boss', 'empire'),
	[double]$Rate = 0.25,
	[string]$Quality = 'Level21',
	[long]$Place = 105332462357544
)
$ErrorActionPreference = 'Stop'
$len = @{ crumb = 2.5; build = 3.5; grow = 4; research = 1.5; queen = 1.5; march = 1.3; clash = 2.7; flag = 1.5; market = 3.5; boss = 5; empire = 3 }
New-Item -ItemType Directory -Force "$Out\work" | Out-Null
$work = (Resolve-Path "$Out\work").Path
$speed = $Rate.ToString([Globalization.CultureInfo]::InvariantCulture)
function Lua($code, $model = 'Client') { @{ name = 'execute_luau'; arguments = @{ code = $code; datamodel_type = $model; studio_id = 'AUTO'; timeout = 115 } } }
function Play($on) { @{ name = 'start_stop_play'; arguments = @{ is_start = $on; studio_id = 'AUTO' } } }
function Record($on) { @{ name = 'video_capture'; arguments = @{ is_start = $on; datamodel_type = 'Client'; studio_id = 'AUTO' } } }
function Install($on) {
	$code = [IO.File]::ReadAllText("$PSScriptRoot\install.luau").Replace('true --[[ON]]', $on).Replace('--[[CLOCK]]', [IO.File]::ReadAllText("$PSScriptRoot\FilmClock.luau"))
	Lua $code 'Edit'
}
function Send($calls, $name) {
	[IO.File]::WriteAllText("$work\$name.json", (ConvertTo-Json @($calls) -Depth 8))
	$log = & "$PSScriptRoot\studio-mcp.ps1" -Calls "$work\$name.json" -Place $Place -TimeoutSec 125 | Out-String
	[IO.File]::WriteAllText("$work\$name.log", $log)
	[regex]::Matches($log, '"text":\s+"(FILM[^"]{0,300})"') | ForEach-Object { $_.Groups[1].Value } | Out-Host
	$log
}
$calls = @(
	(Install 'true'), (Play $true),
	(Lua 'local p = game:GetService("Players").LocalPlayer; local t = os.clock(); while not p:GetAttribute("ClientReady") and os.clock() - t < 60 do task.wait(0.2) end task.wait(3) return "FILM ready " .. tostring(p:GetAttribute("ClientReady"))'),
	(Lua "settings().Rendering.QualityLevel = Enum.QualityLevel.$Quality task.wait(1) return 'FILM quality ' .. tostring(settings().Rendering.QualityLevel)")
)
foreach ($s in $Scenes) {
	$calls += Lua "local w = workspace w:SetAttribute('TrailerRate', $speed) w:SetAttribute('TrailerHold', true) w:SetAttribute('TrailerStage', '$s') local t = os.clock() while not w:GetAttribute('TrailerReady') and os.clock() - t < 110 do task.wait(0.1) end return 'FILM $s staged ' .. tostring(w:GetAttribute('TrailerReady')) .. string.format(' in %.0f s', os.clock() - t)" 'Server'
	$calls += Record $true
	$calls += Lua "workspace:SetAttribute('TrailerHold', nil) return 'go'" 'Server'
	$calls += Lua "local w, n, t = workspace, 0, os.clock() while w:GetAttribute('TrailerStage') and os.clock() - t < 60 do game:GetService('RunService').RenderStepped:Wait() n += 1 end return string.format('FILM $s %.0f fps live, %.0f fps in the film, %.0f s', n / (os.clock() - t), n / (os.clock() - t) / $speed, os.clock() - t)"
	$calls += Record $false
}
try { $log = Send $calls 'film' }
finally {
	$null = Send @((Lua "settings().Rendering.QualityLevel = Enum.QualityLevel.Automatic return 'quality back'"), (Play $false), (Install 'false'), @{ name = 'get_console_output'; arguments = @{ studio_id = 'AUTO' } }) 'after'
}
$clips = @([regex]::Matches($log, '[A-Z]:[^"]*?\.mp4') | ForEach-Object { $_.Value -replace '\\+', '\' } | Select-Object -Unique)
"$($clips.Count) recordings for $($Scenes.Count) scenes"
$i = 0
foreach ($c in $clips) {
	$s = $Scenes[$i]; $i++
	Push-Location $work
	ffmpeg -v error -y -i $c -vf "scale=64:36,signalstats,metadata=print:key=lavfi.signalstats.VAVG:file=stats.txt" -an -f null -
	Pop-Location
	$t = 0
	$rows = foreach ($line in Get-Content "$work\stats.txt") { if ($line -match 'pts_time:([\d.]+)') { $t = [double]$Matches[1] } elseif ($line -match 'VAVG=([\d.]+)') { [pscustomobject]@{ T = $t; Pink = [double]$Matches[1] -gt 190 } } }
	$pink = @($rows | Where-Object Pink)
	$gap = $null
	for ($k = 1; $k -lt $pink.Count; $k++) { if ($pink[$k].T - $pink[$k - 1].T -gt 1) { $gap = $k; break } }
	if ($null -eq $gap) { "no slates in $s ($c)"; continue }
	$from = ($rows | Where-Object { $_.T -gt $pink[$gap - 1].T } | Select-Object -First 1).T
	$real = $pink[$gap].T - $from
	$seen = @($rows | Where-Object { $_.T -ge $from -and $_.T -lt $pink[$gap].T }).Count
	$k = $len[$s] / $real # squeezed to its length in the film
	$f = $k.ToString([Globalization.CultureInfo]::InvariantCulture)
	ffmpeg -v error -y -ss $from -t $real -i $c -vf "setpts=(PTS-STARTPTS)*$f,fps=60,scale=1920:1080:force_original_aspect_ratio=increase:flags=lanczos,crop=1920:1080" -t $len[$s] -an -c:v libx264 -preset veryfast -crf 16 -pix_fmt yuv420p "$Out\$s.mp4"
	"{0}: {1:n1} s recorded for {2} s of film, {3:n0} frames per second of film" -f $s, $real, $len[$s], ($seen / $len[$s])
}
