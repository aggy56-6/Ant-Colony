# Finds a take between the pink frames of a recording and saves it, still in slow motion, cropped to 16:9.
#   trim.ps1 -In <recording> -Out <clip> [-Tall]     (-Tall: filmed with the camera on its side; turned upright to 9:16)
param([string]$In, [string]$Out, [switch]$Tall)
$ErrorActionPreference = 'Stop'
$folder = Split-Path $Out
New-Item -ItemType Directory -Force $folder | Out-Null
$stats = [IO.Path]::GetFileNameWithoutExtension($Out) + '.stats'
Push-Location $folder
ffmpeg -v fatal -y -i $In -vf "scale=64:36,signalstats,metadata=print:key=lavfi.signalstats.VAVG:file=$stats" -an -fps_mode passthrough -f null -
$t = 0
$rows = foreach ($line in Get-Content $stats) {
	if ($line -match 'pts_time:([\d.]+)') { $t = [double]$Matches[1] }
	elseif ($line -match 'VAVG=([\d.]+)') { [pscustomobject]@{ T = $t; Pink = [double]$Matches[1] -gt 190 } }
}
Remove-Item $stats
Pop-Location
$turn = if ($Tall) { ",transpose=2" } else { "" }
$pink = @($rows | Where-Object Pink)
for ($k = 1; $k -lt $pink.Count; $k++) {
	if ($pink[$k].T - $pink[$k - 1].T -gt 1) {
		$seen = @($rows | Where-Object { $_.T -gt $pink[$k - 1].T -and $_.T -lt $pink[$k].T })
		if ($seen.Count -lt 10) { continue } # the recorder stuttered on the slate
		$from = $seen[0].T
		$long = $pink[$k].T - $from
		ffmpeg -v fatal -y -ss $from -t $long -i $In -vf "setpts=PTS-STARTPTS,scale=1920:1080:force_original_aspect_ratio=increase:flags=lanczos,crop=1920:1080$turn" -fps_mode passthrough -an -c:v libx264 -preset veryfast -crf 14 -pix_fmt yuv420p $Out
		return "{0}: {1} frames in {2:n1} s" -f (Split-Path $Out -Leaf), $seen.Count, $long
	}
}
"no slates in $In"
