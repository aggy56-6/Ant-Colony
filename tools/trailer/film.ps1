# Films scenes in the running film copy of the place, in slow motion at the highest quality. Saves the recordings in raw and
# the takes, still slow, in slow; cut.ps1 makes the film of them. "tall:grow" films a scene for the vertical film.
#   film.ps1 -Out <folder> [-Scenes clash,boss] [-Rate 0.25] [-Quality Level21]
# Needs Studio open on the copy (Workspace attribute Trailer = true) with Rojo connected, and ffmpeg.
param(
	[string]$Out,
	[string[]]$Scenes = @('crumb', 'build', 'grow', 'collect', 'tree_colony', 'storm', 'tree_swarm', 'attack', 'watch', 'clash', 'flag', 'market', 'race', 'dash', 'arena', 'trial', 'boss', 'prestige', 'empire'),
	[double]$Rate = 0.25,
	[string]$Quality = 'Level21',
	[string]$Place = "105332462357544" # or the name of a place file open in Studio
)
$ErrorActionPreference = 'Stop'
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
foreach ($scene in $Scenes) {
	$s = $scene.Replace("tall:", ""); $tall = "$($scene -ne $s)".ToLower()
	$calls += Lua "local w = workspace w:SetAttribute('TrailerRate', $speed) w:SetAttribute('TrailerTall', $tall) w:SetAttribute('TrailerHold', true) w:SetAttribute('TrailerStage', '$s') local t = os.clock() while not w:GetAttribute('TrailerReady') and os.clock() - t < 110 do task.wait(0.1) end return 'FILM $s staged ' .. tostring(w:GetAttribute('TrailerReady')) .. string.format(' in %.0f s', os.clock() - t)" 'Server'
	$calls += Record $true
	$calls += Lua "workspace:SetAttribute('TrailerHold', nil) return 'go'" 'Server'
	$calls += Lua "local w, n, t = workspace, 0, os.clock() while w:GetAttribute('TrailerStage') and os.clock() - t < 100 do game:GetService('RunService').RenderStepped:Wait() n += 1 end return string.format('FILM $s %.0f fps live, %.0f fps in the film, %.0f s', n / (os.clock() - t), n / (os.clock() - t) / $speed, os.clock() - t)"
	$calls += Record $false
}
# A view that is small or has the wrong shape would be stretched and cut: nothing is filmed then.
$look = Lua "local v = workspace.CurrentCamera.ViewportSize return string.format('FILM view %d x %d', v.X, v.Y)" 'Edit'
if ((Send @($look) 'view') -notmatch 'FILM view (\d+) x (\d+)') { throw 'no view in Studio' }
$wide, $high = [int]$Matches[1], [int]$Matches[2]
if ($wide -lt 1200 -or $wide / $high -lt 1.7 -or $wide / $high -gt 2.05) { throw "the view is $wide x $high. Close Studio's panels until it is at least 1200 wide and about 16:9" }
try { $log = Send $calls 'film' }
finally {
	$null = Send @((Lua "settings().Rendering.QualityLevel = Enum.QualityLevel.Automatic return 'quality back'"), (Play $false), (Install 'false'), @{ name = 'get_console_output'; arguments = @{ studio_id = 'AUTO' } }) 'after'
}
# Every scene has two calls of the recorder. A recording that got long comes back as several files: they are joined again.
$parts = @($log -split '--- video_capture' | Select-Object -Skip 1)
New-Item -ItemType Directory -Force "$Out\raw" | Out-Null
$seen = @()
for ($i = 0; $i -lt $Scenes.Count; $i++) {
	$name = $Scenes[$i].Replace(':', '_')
	$text = "$($parts[2 * $i]) $($parts[2 * $i + 1])"
	$files = @([regex]::Matches($text, '[A-Z]:[^"]*?\.mp4') | ForEach-Object { $_.Value -replace '\\+', '\' } | Select-Object -Unique | Where-Object { $seen -notcontains $_ })
	$seen += $files
	if (-not $files.Count) { "no recording of $name"; continue }
	if ($files.Count -eq 1) { Copy-Item $files[0] "$Out\raw\$name.mp4" -Force }
	else {
		[IO.File]::WriteAllLines("$work\$name.txt", @($files | ForEach-Object { "file '$($_.Replace('\', '/'))'" }))
		ffmpeg -v error -y -f concat -safe 0 -i "$work\$name.txt" -c copy "$Out\raw\$name.mp4"
	}
	& "$PSScriptRoot\trim.ps1" -In "$Out\raw\$name.mp4" -Out "$Out\slow\$name.mp4" -Tall:($name.StartsWith('tall_'))
}
