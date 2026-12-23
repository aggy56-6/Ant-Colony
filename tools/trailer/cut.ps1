# Cuts the trailer from the slow clips that trim.ps1 made: speeds them up, puts the cuts on the beat, adds captions and sound.
#   cut.ps1 -Clips <folder> -Captions <folder> -Out <mp4> [-Show all|name|none] [-Opening crumb] [-Tall]
# -Effects <wav>: also saves the sound effects alone, to look for silent moments.
# -Show name: only the game's name at the end, no other words. -Tall: 1080x1920, from the clips called tall_...
param([string]$Clips, [string]$Captions, [string]$Out, [string]$Show = 'all', [string]$Opening = 'crumb', [switch]$Tall, [string]$Effects)
$ErrorActionPreference = 'Stop'
[Threading.Thread]::CurrentThread.CurrentCulture = [Globalization.CultureInfo]::InvariantCulture
$repo = Split-Path (Split-Path $PSScriptRoot)
$audio = Join-Path $repo 'assets\audio'

# music_day1 has a beat every 0.508 s, music_battle every 0.4 s; the battle starts with the march
$take = [ordered]@{ crumb = 2.0; build = 3.56; grow = 3.05; research = 1.52; queen = 2.03; march = 1.2; clash = 2.4; flag = 1.2; market = 2.8; trial = 2.8; boss = 4.4; empire = 2.8 }
$full = @{ grow = 3.6; clash = 2.8; flag = 1.5 } # these run at the pace of this length and lose their end
$skip = @{ trial = 0.15 } # the part of a clip left out at its start
$at = @{}
$total = 0.0
foreach ($s in $take.Keys) { $at[$s] = [math]::Round($total, 3); $total += $take[$s] }
$total = [math]::Round($total, 3)
$grade = @{
	boss = "curves=all='0/0 0.15/0.18 0.5/0.48 1/0.95',eq=saturation=1.02,colorbalance=bh=0.02"
	trial = "curves=all='0/0 0.5/0.42 0.8/0.66 1/0.92',eq=saturation=1.08"
	market = 'eq=gamma=1.25:contrast=1.04:saturation=1.08'
}
$words = @( # picture, from, to, height of its middle
	@('build', ($at.build + 2.05), ($at.grow - 0.05), 0.76),
	@('grow', ($at.grow + 0.5), ($at.research - 0.4), 0.76),
	@('research', ($at.research + 0.1), ($at.queen - 0.04), 0.76),
	@('upgrade', ($at.queen + 0.35), ($at.march - 0.04), 0.8),
	@('fight', $at.clash, ($at.clash + 1.6), 0.76),
	@('prosper', ($at.market + 0.9), ($at.trial - 0.1), 0.76),
	@('survive', ($at.trial + 0.8), ($at.boss - 0.1), 0.76),
	@('name', ($at.empire + 1.0), $total, 0.42),
	@('play', ($at.empire + 1.6), $total, 0.70)
)
$hits = @( # effect, when, volume; a file in sounds, or one of the game's own effects
	@('march', 0.05, 0.5), @('dig', 0.35, 0.4), @('dig', 0.95, 0.5), @('riser', ($at.build - 1.05), 0.45),
	@('boom', $at.build, 0.45), @('place', ($at.build + 0.7), 1), @('dig', ($at.build + 0.75), 0.7), @('place', ($at.build + 1.35), 1),
	@('dig', ($at.build + 1.4), 0.7), @('place', ($at.build + 1.85), 1), @('built', ($at.build + 1.95), 0.9),
	@('built', ($at.build + 2.7), 0.7), @('hatch', ($at.build + 3.1), 0.7),
	@('construct', ($at.grow + 0.05), 0.8), @('collect', ($at.grow + 0.45), 0.8), @('collect', ($at.grow + 0.97), 0.8),
	@('coin', ($at.grow + 1.5), 0.8), @('hatch', ($at.grow + 1.8), 0.7), @('collect', ($at.grow + 2.12), 0.8), @('coin', ($at.grow + 2.6), 0.7),
	@('open', $at.research, 0.9), @('click', ($at.research + 0.5), 1), @('learn', ($at.research + 0.55), 0.7), @('click', ($at.research + 1.0), 1),
	@('tick', ($at.queen - 0.12), 0.8), @('tick', $at.queen, 0.8), @('tick', ($at.queen + 0.1), 0.8), @('queen', ($at.queen + 0.2), 0.9),
	@('wings', ($at.queen + 0.5), 0.4), @('thunder', ($at.queen + 1.25), 0.5),
	@('horn', $at.march, 1), @('march', $at.march, 0.8), @('riser', ($at.clash - 1.05), 0.35),
	@('slam', $at.clash, 0.9), @('boom', $at.clash, 0.6), @('battle', $at.clash, 0.7), @('bite', ($at.clash + 0.3), 0.8), @('spit', ($at.clash + 0.6), 0.7),
	@('splat', ($at.clash + 0.9), 0.8), @('bite', ($at.clash + 1.2), 0.8), @('zap', ($at.clash + 1.5), 0.6), @('splat', ($at.clash + 1.9), 0.8),
	@('flag', ($at.flag + 0.05), 0.8), @('capture', ($at.flag + 0.1), 1),
	@('travel', $at.market, 0.9), @('wings', ($at.market + 0.1), 0.8), @('open', ($at.market + 0.9), 0.7), @('coin', ($at.market + 1.4), 0.8),
	@('purchase', ($at.market + 1.7), 0.7), @('coin', ($at.market + 2.3), 0.7),
	@('crowd', $at.trial, 0.6), @('boom', ($at.trial + 0.15), 0.6), @('thunder', ($at.trial + 0.15), 0.75), @('whoosh', ($at.trial + 1.45), 1),
	@('battle', ($at.trial + 0.3), 0.5), @('splat', ($at.trial + 1.2), 0.7), @('zap', ($at.trial + 1.9), 0.7), @('bite', ($at.trial + 2.2), 0.8), @('splat', ($at.trial + 2.45), 0.8),
	@('weather', $at.boss, 0.9), @('roar', ($at.boss + 0.15), 1), @('battle', ($at.boss + 0.6), 0.5), @('bite', ($at.boss + 1.3), 0.8),
	@('spit', ($at.boss + 1.7), 0.7), @('splat', ($at.boss + 2.05), 0.8), @('riser', ($at.boss + 2.55), 0.5), @('slam', ($at.boss + 3.6), 1), @('boom', ($at.boss + 3.6), 0.9),
	@('march', ($at.empire + 0.1), 0.5), @('boom', ($at.empire + 1.0), 0.6), @('reward', ($at.empire + 1.0), 0.9), @('heal', ($at.empire + 1.9), 0.5)
)
$k = 0
foreach ($s in 'grow', 'research', 'queen', 'march', 'flag', 'market', 'trial', 'boss', 'empire') { # a rush of air on the cuts
	$hits += , @(('whoosh', 'whoosh2')[$k % 2], ($at[$s] - 0.08), 0.6)
	$k++
}if ($Show -eq 'none') { $words = @() } elseif ($Show -eq 'name') { $words = @($words | Where-Object { $_[0] -eq 'name' }) }
foreach ($w in $words) { $hits += , @('pop', $w[1], 0.55) }
$zoom = 1
if ($Tall) {
	$zoom = 0.76
	foreach ($w in $words) {
		if ($w[0] -eq 'name') { $w[0] = 'name_tall'; $w[3] = 0.36 } elseif ($w[0] -eq 'play') { $w[3] = 0.58 } else { $w[3] = 0.74 }
	}
}
# menus are wide: in a tall film they lie over a blurred copy of the picture
$menu = @{ research = '1300:970:310:45'; queen = '860:1080:530:0' }
$graph = [IO.Path]::GetTempFileName()
$wav = "$Out.wav"

################ sound
$map = [IO.File]::ReadAllText((Join-Path $repo 'src\shared\Config\SoundMap.luau'))
$day = [math]::Round($at.march - $at.build, 3)
$war = [math]::Round($total - $at.march, 3)
$a = @(
	"[0]atrim=0:3.2,afade=t=in:d=0.2,afade=t=out:st=2.4:d=0.8,volume=1.6,aresample=48000[a0]"
	"[1]atrim=0.26:$(0.26 + $day),asetpts=PTS-STARTPTS,afade=t=out:st=$($day - 0.12):d=0.12,volume=1.1,aresample=48000,adelay=$([int]($at.build * 1000)):all=1[a1]"
	"[2]atrim=0.03:$(0.03 + $war),asetpts=PTS-STARTPTS,afade=t=out:st=$($war - 0.3):d=0.3,volume=0.9,aresample=48000,adelay=$([int]($at.march * 1000)):all=1[a2]"
)
$sounds = '-i', "$audio\ambience_meadow.ogg", '-i', "$audio\music_day1.ogg", '-i', "$audio\music_battle.ogg"
$all = ''
for ($k = 0; $k -lt $hits.Count; $k++) {
	$name, $when, $loud = $hits[$k]
	$own = "$PSScriptRoot\sounds\$name.ogg"
	if (Test-Path $own) {
		$sounds += '-i', $own
		$cut = ''
	} elseif ($map -match "\b$name = \{ ([\d.]+), ([\d.]+) \}") {
		$sounds += '-i', "$audio\effects.ogg"
		$cut = "atrim=$($Matches[1]):$($Matches[2]),asetpts=PTS-STARTPTS,"
	} else { throw "no sound $name" }
	$a += "[$($k + 3)]aresample=48000,${cut}aformat=channel_layouts=stereo,volume=$loud,adelay=$([int]($when * 1000)):all=1[h$k]"
	$all += "[h$k]"
}
$a += "${all}amix=inputs=$($hits.Count):normalize=0:duration=longest,apad=whole_dur=$total,atrim=0:$total,asplit[fx][alone]"
$a += "[a0][a1][a2][fx]amix=inputs=4:normalize=0:duration=longest,apad=whole_dur=$total,atrim=0:$total,aformat=channel_layouts=stereo[mix]"
[IO.File]::WriteAllText($graph, $a -join ";`n")
$only = if ($Effects) { $Effects } else { 'NUL' }
ffmpeg -v error -y @sounds -/filter_complex $graph -map '[mix]' -c:a pcm_f32le $wav -map '[alone]' -c:a pcm_f32le -f wav $only
if ($LASTEXITCODE) { throw 'sound failed' }
function Get-Loudness($file) {
	$log = (cmd /c "ffmpeg -hide_banner -nostats -i `"$file`" -af ebur128=peak=true -vn -f null - 2>&1") -join "`n"
	[double]([regex]::Matches($log, 'I:\s+(-?[\d.]+) LUFS') | Select-Object -Last 1).Groups[1].Value
	[double]([regex]::Matches($log, 'Peak:\s+(-?[\d.]+) dBFS') | Select-Object -Last 1).Groups[1].Value
}
$gain = [math]::Round(-14 - (Get-Loudness $wav)[0], 2)

################ picture
$in = @()
$f = @()
$n = 0
$frames = 0
$sum = 0.0
foreach ($s in $take.Keys) {
	$sum += $take[$s]
	$count = [int][math]::Round($sum * 60) - $frames # whole frames, without drifting off the beat
	$frames += $count
	$file = if ($s -eq 'crumb') { $Opening } else { $s }
	if ($Tall -and -not $menu[$s]) { $file = "tall_$file" }
	$real = [double](ffprobe -v error -show_entries format=duration -of csv=p=0 "$Clips\$file.mp4")
	$late = if ($skip[$s]) { [math]::Round($real * $skip[$s], 3) } else { 0 }
	$real -= $late
	$in += '-ss', "$late", '-i', "$Clips\$file.mp4"
	$long = if ($full[$s]) { $full[$s] } else { $count / 60 }
	$pace = "(PTS-STARTPTS)*$([math]::Round($long / $real, 6))"
	if ($s -eq 'boss') { # the first 3.4 of its 5 seconds a little faster, the last blow slowed down
		$x = "((PTS-STARTPTS)*TB*$([math]::Round(5 / $real, 6)))"
		$pace = "'if(lt($x,3.4),$x*2.4/3.4,2.4+($x-3.4)*2/1.6)/TB'"
	}
	$shape = if ($Tall -and $menu[$s]) { ",split[b$n][m$n];[b$n]scale=-2:1920,crop=1080:1920,gblur=sigma=28,eq=brightness=-0.06[d$n];[m$n]crop=$($menu[$s]),scale=1080:-2:flags=lanczos[o$n];[d$n][o$n]overlay=0:(H-h)/2" } else { '' }
	$look = if ($grade[$s]) { $grade[$s] } else { 'eq=contrast=1.04:saturation=1.06' }
	$f += "[$n]setpts=$pace,fps=60,tpad=stop_mode=clone:stop_duration=1,trim=end_frame=$count,setpts=PTS-STARTPTS,$look$shape,setsar=1[v$n]"
	$n++
}
$f += ((0..($n - 1) | ForEach-Object { "[v$_]" }) -join '') + "concat=n=${n}:v=1:a=0[p0]"
$last = 'p0'
if ($words.Count) {
	$i = 0
	foreach ($w in $words) {
		$i++
		$from = [math]::Round($w[1], 3)
		$long = [math]::Round($w[2] - $w[1], 3)
		$in += '-loop', '1', '-framerate', '60', '-t', "$long", '-i', "$Captions\$($w[0]).png"
		$size = 'if(lt(t,0.12),0.5+5*t,if(lt(t,0.24),1.1-0.8333*(t-0.12),1))' # springs open, a little too large at first
		$fade = if ($w[2] -ge $total) { '' } else { ",fade=t=out:st=$($long - 0.1):d=0.1:alpha=1" }
		$f += "[$n]format=rgba$fade,scale=w='2*trunc(iw*$zoom*$size/2)':h='2*trunc(ih*$zoom*$size/2)':eval=frame,setpts=PTS+$from/TB[c$i]"
		$f += "[$last][c$i]overlay=x='(W-w)/2':y='H*$($w[3])-h/2':eof_action=pass[p$i]"
		$last = "p$i"
		$n++
	}
}
$in += '-i', $wav
$f += "[$n]volume=${gain}dB,alimiter=limit=0.84:level=0,aresample=48000[sound]"
[IO.File]::WriteAllText($graph, $f -join ";`n")
ffmpeg -v error -y @in -/filter_complex $graph -map "[$last]" -map '[sound]' -frames:v $frames -c:v libx264 -preset medium -crf 17 -pix_fmt yuv420p -r 60 -c:a aac -b:a 256k -movflags +faststart $Out
if ($LASTEXITCODE) { throw 'picture failed' }
Remove-Item $graph, $wav
$end = Get-Loudness $Out
"$frames frames, $total s, $($end[0]) LUFS, peak $($end[1]) dB"
$at.GetEnumerator() | Sort-Object Value | ForEach-Object { '{0} {1:n2}' -f $_.Key, $_.Value }
