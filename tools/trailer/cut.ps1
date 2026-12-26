# Cuts the trailer from the slow clips that trim.ps1 made: speeds them up, puts the cuts on the beat, lays the clips into the
# skill tree, lays the drawn opening, transitions and end card over them, adds captions and sound. <Captions> is what draw.ps1 made.
# A scene that has no take yet is shown with an old one ($stand), marked in the picture.
#   cut.ps1 -Clips <folder> -Captions <folder> -Out <mp4> [-Show all|name|none] [-Tall] [-Crf 17]
# -Effects <wav>: also saves the sound effects alone, to look for silent moments.
# -Part collect,tree_colony,storm: just these clips, silent and without words, to look at the way from one to the next.
# -Film <mp4>: keeps the picture of this finished film and only makes the sound again.
# -Keep: for trying things out. Keeps the finished clips in the temporary folder and uses them again the next time, so only words,
# drawings and sound are new; delete that folder after a new take or a change of lengths.
# -Show name: only the game's name at the end, no other words. -Tall: 1080x1920, from the clips called tall_...
param([string]$Clips, [string]$Captions, [string]$Out, [string]$Show = 'all', [switch]$Tall, [string]$Effects, [int]$Crf = 17, [string[]]$Part, [string]$Film, [switch]$Keep)
$ErrorActionPreference = 'Stop'
[Threading.Thread]::CurrentThread.CurrentCulture = [Globalization.CultureInfo]::InvariantCulture
$repo = Split-Path (Split-Path $PSScriptRoot)
$audio = Join-Path $repo 'assets\audio'
$work = Join-Path ([IO.Path]::GetTempPath()) ("trailer_" + [IO.Path]::GetFileNameWithoutExtension($Out))
New-Item -ItemType Directory -Force $work | Out-Null
$made = $Keep -and (Test-Path "$work\made")

################ the edit
# music_day1 has a beat every 0.508 s, music_battle every 0.4 s; the battle starts with the second look at the tree
$d, $b = 0.508, 0.4
$take = [ordered]@{
	crumb = 1.6; build = 5 * $d; grow = 5 * $d; collect = 2 * $d; tree_colony = 1.26; storm = 8 * $d - 1.26
	tree_swarm = 3 * $b; attack = 3 * $b; watch = 4 * $b; clash = 2 * $b; flag = 2 * $b; market = 5 * $b; race = 2 * $b; dash = 2 * $b
	arena = 2 * $b; trial = 2 * $b; boss = 8 * $b; prestige = 5 * $b; empire = 2.2
}
$stand = @{ attack = 'send'; watch = 'march'; prestige = 'grow' }
function Find-Clip($s) {
	$pre = if ($Tall) { 'tall_' } else { '' }
	if (-not (Test-Path "$Clips\$pre$s.mp4") -and $stand[$s]) { $s = $stand[$s] }
	"$Clips\$pre$s.mp4"
}
$full = @{ crumb = 2.5; collect = 2.2; clash = 2.7; attack = 2.2; watch = 2.4; race = 1.2; dash = 1.2; arena = 2.6; trial = 2.4 } # seconds the whole clip would take at the pace it is shown; the others are shown whole
$skip = @{ trial = 0.2; crumb = 0.255; arena = 0.25 } # the part of a clip left out at its start
# seconds of the slow clips at whose start and end the filmed veil of crumbs, dirt or dust still covers the picture
$veiled = @{ crumb = 0, 0; build = 0.8, 1.05; grow = 0.8, 0; boss = 0, 1.05; empire = 1.35, 0 }
if ($Tall) { $veiled.grow = 1.35, 0 } # there it goes past the edge for longer
# there the film flies through the cut instead: into the picture (1) or out of it (-1)
$fly = @{ crumb = -1; build = 1 }
$DEPART, $ARRIVE = 0.3, 0.42 # seconds before and after the cut
$LAY = 0.42 # seconds a clip is still, or already, seen through its chamber
$EASE = 2.2 # how much slower the way through the tree starts and ends than it is half way: 1 is even
$tree = @{ # the clips before and after, and the two chambers: x, y, radius (ResearchLayout)
	tree_colony = 'collect', 'storm', -250, -50, 42, 0, 230, 58
	tree_swarm = 'storm', 'attack', -210, -40, 42, 160, -200, 42
}
$at = @{}
$total = 0.0
foreach ($s in $take.Keys) { $at[$s] = [math]::Round($total, 3); $total += $take[$s] }
$total = [math]::Round($total, 3)
$grade = @{
	boss = "curves=all='0/0 0.15/0.18 0.5/0.48 1/0.95',eq=saturation=1.02,colorbalance=bh=0.02"
	arena = "curves=all='0/0 0.5/0.42 0.8/0.66 1/0.92',eq=saturation=1.08"
	trial = "curves=all='0/0 0.5/0.42 0.8/0.66 1/0.92',eq=saturation=1.08"
	market = 'eq=gamma=1.25:contrast=1.04:saturation=1.08'
}
$SMASH = $at.boss + 2.11 # the Mantis hits the ground
$STRIKE = $at.storm - $LAY + 1.1 * ($take.storm + 2 * $LAY) / 3.4 # the lightning
$SETTLE = $STRIKE + 0.72 * ($take.storm + 2 * $LAY) / 3.4 # the counter over the egg stands still (Odds.luau)
$PRESS = $at.attack - $LAY + 0.7 / 2.2 * $full.attack # the Attack button goes down (Press.luau); the clip starts in its chamber
$SPELL = $at.watch + 0.2 / 2.8 * $full.watch # the spell lands: 1.5 s after the cast, 0.2 s into the take (Stage.luau)
$BURST = $at.prestige + 3.3 / 4.2 * $take.prestige # the star bursts (PrestigeFilm.luau)
$words = @( # picture, from, to, height of its middle
	@('build', ($at.build + 1.5), ($at.grow - 0.1), 0.76),
	@('grow', ($at.grow + 0.4), ($at.collect - 0.1), 0.76),
	@('hatch', ($STRIKE + 0.25), ($at.tree_swarm - 0.05), 0.8),
	@('fight', ($at.watch + 0.1), ($at.flag - 0.05), 0.76),
	@('prosper', ($at.market + 0.5), ($at.race - 0.4), 0.76),
	@('compete', ($at.race + 0.34), ($at.arena - 0.05), 0.88),
	@('survive', ($at.arena + 0.1), ($at.boss - 0.1), 0.76),
	@('prestige', ($at.prestige + 0.45), ($at.empire - 0.3), 0.76),
	@('play', ($at.empire + 1.35), $total, 0.75)
)
# drawn sequences: name, first frame. Their frames before the cut are LEAD in draw.mjs.
$layers = @(
	@('light', 0), @('tunnel', ([math]::Round($at.race * 60) - 22)), @('shatter', ([math]::Round($at.prestige * 60) - 38)),
	@('end', [math]::Round($at.empire * 60)), @('star', ([math]::Round($at.empire * 60) - 18))
)
if ($Show -eq 'none') { $layers = @($layers | Where-Object { $_[0] -ne 'end' }) }
. "$PSScriptRoot\hits.ps1" # $hits: effect, when, volume, side (-1 left to 1 right), seconds it swells and fades (a pass)
if ($Show -eq 'none') { $words = @() } elseif ($Show -eq 'name') { $words = @() }
foreach ($w in $words) { $hits += , @('pop', $w[1], 0.5) }
$zoom = 1
if ($Tall) {
	$zoom = 0.76
	foreach ($w in $words) {
		if ($w[0] -eq 'play') { $w[3] = 0.71 } elseif ($w[0] -eq 'compete') { $w[3] = 0.86 } else { $w[3] = 0.74 }
	}
}
foreach ($s in $stand.Keys) { if ((Find-Clip $s) -like "*$($stand[$s]).mp4") { $words += , @('standin', $at[$s], ($at[$s] + $take[$s]), 0.06) } }
$graph = "$work\graph.txt"
$wav = "$work\sound.wav"

################ sound
$map = [IO.File]::ReadAllText((Join-Path $repo 'src\shared\Config\SoundMap.luau'))
$split = $map.IndexOf('effects_more')
$one, $more = $map.Substring(0, $split), $map.Substring($split)
$day = [math]::Round($at.tree_swarm - $at.build, 3)
$war = [math]::Round($at.boss - $at.tree_swarm, 3)
$last = [math]::Round($total - $at.boss, 3)
function Hush($a, $b, $low) { "volume='if(between(t,$([math]::Round($a, 3)),$([math]::Round($b, 3))),$low,1)':eval=frame" } # in the film's own time
$a = @(
	"[0]atrim=0:2.8,afade=t=in:d=0.2,afade=t=out:st=2:d=0.8,volume=1.6,aresample=48000[a0]"
	"[1]atrim=0.26:$(0.26 + $day),asetpts=PTS-STARTPTS,afade=t=out:st=$($day - 0.1):d=0.1,volume=1.1,aresample=48000,adelay=$([int]($at.build * 1000)):all=1,$(Hush ($STRIKE - 0.3) ($STRIKE + 0.12) 0.12)[a1]"
	"[2]atrim=0.03:$(0.03 + $war),asetpts=PTS-STARTPTS,afade=t=out:st=$($war - 0.1):d=0.1,volume=0.9,aresample=48000,adelay=$([int]($at.tree_swarm * 1000)):all=1[a2]"
	"[3]atrim=0.05:$(0.05 + $last),asetpts=PTS-STARTPTS,afade=t=out:st=$($last - 0.4):d=0.4,volume=1.0,aresample=48000,adelay=$([int]($at.boss * 1000)):all=1,$(Hush ($SMASH - 0.36) ($SMASH + 0.2) 0.05)[a3]"
)
$sounds = '-i', "$audio\ambience_meadow.ogg", '-i', "$audio\music_day1.ogg", '-i', "$audio\music_battle.ogg", '-i', "$audio\music_boss.ogg"
$all = ''
for ($k = 0; $k -lt $hits.Count; $k++) {
	$name, $when, $loud, $side, $pass = $hits[$k]
	$own = "$PSScriptRoot\sounds\$name.ogg"
	$cut = ''
	if (Test-Path $own) { $sounds += '-i', $own }
	else {
		$from = if ($one -match "\b$name = \{ ([\d.]+), ([\d.]+) \}") { 'effects' } elseif ($more -match "\b$name = \{ ([\d.]+), ([\d.]+) \}") { 'effects_more' } else { throw "no sound $name" }
		$sounds += '-i', "$audio\$from.ogg"
		$cut = "atrim=$($Matches[1]):$($Matches[2]),asetpts=PTS-STARTPTS,"
	}
	if ($pass) { # one of many, going by: another piece of the sound each time
		$piece = ($k * 0.13) % 0.9
		$cut = "atrim=$([math]::Round($piece, 3)):$([math]::Round($piece + $pass, 3)),asetpts=PTS-STARTPTS,afade=t=in:d=$([math]::Round($pass * 0.45, 3)):curve=qsin,afade=t=out:st=$([math]::Round($pass * 0.5, 3)):d=$([math]::Round($pass * 0.5, 3)),"
	}
	$left, $right = [math]::Round([math]::Min(1.0, 1 - $side * 0.85), 3), [math]::Round([math]::Min(1.0, 1 + $side * 0.85), 3)
	$a += "[$($k + 4)]aresample=48000,${cut}aformat=channel_layouts=stereo,pan=stereo|c0=$left*c0|c1=$right*c1,volume=$loud,adelay=$([int]([math]::Max(0.0, $when) * 1000)):all=1[h$k]"
	$all += "[h$k]"
}
$a += "${all}amix=inputs=$($hits.Count):normalize=0:duration=longest,apad=whole_dur=$total,atrim=0:$total,asplit[fx][alone]"
$a += "[a0][a1][a2][a3][fx]amix=inputs=5:normalize=0:duration=longest,apad=whole_dur=$total,atrim=0:$total,aformat=channel_layouts=stereo[mix]"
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
if ($Film) {
	ffmpeg -v error -y -i $Film -i $wav -map 0:v -map 1:a -c:v copy -af "volume=${gain}dB,alimiter=limit=0.8:level=0,aresample=48000" -c:a aac -b:a 256k -movflags +faststart $Out
	if ($LASTEXITCODE) { throw "sound failed" }
	Remove-Item $work -Recurse
	"$((Get-Loudness $Out) -join " LUFS, peak ") dB"
	return
}

################ picture
# Every clip by itself first, at 60 frames a second, with what the tree shows of it before and after.
$count = @{}; $frames = 0; $sum = 0.0
foreach ($s in $take.Keys) {
	$sum += $take[$s]
	$count[$s] = [int][math]::Round($sum * 60) - $frames # whole frames, without drifting off the beat
	$frames += $count[$s]
}
$over = [int][math]::Round($LAY * 60)
$before = @{}; $after = @{}
foreach ($s in $tree.Keys) { $after[$tree[$s][0]] = $over; $before[$tree[$s][1]] = $over }
$code = '-c:v', 'libx264', '-preset', 'veryfast', '-crf', '10', '-pix_fmt', 'yuv420p', '-r', '60'
$wanted = @($take.Keys | Where-Object { -not $Part -or $Part -contains $_ })
$todo = if ($made) { @() } else { $wanted }
$running = @()
foreach ($s in $todo) {
	$file = Find-Clip $s
	$real = [double](ffprobe -v error -show_entries format=duration -of csv=p=0 $file)
	$n = $count[$s] + [int]$before[$s] + [int]$after[$s]
	$head, $tail = if ($veiled[$s]) { $veiled[$s] } else { 0, 0 }
	$late = if ($skip[$s]) { [math]::Round($real * $skip[$s], 3) } else { 0 }
	if ($head) { $late = $head }
	$long = if ($full[$s]) { $full[$s] } else { $n / 60 / (1 - [double]$skip[$s]) }
	$pace = "(PTS-STARTPTS)*$([math]::Round($long / $(if ($full[$s]) { $real } else { $real - $head - $tail }), 6))"
	if ($s -eq 'boss') { # the first 3.2 of its 5 seconds a lot faster, the last blow slowed down
		$x = "((PTS-STARTPTS)*TB*$([math]::Round(5 / $real, 6)))"
		$pace = "'if(lt($x,3.2),$x*1.6/3.2,1.6+($x-3.2)*1.6/$([math]::Round(5 - 5 * $tail / $real - 3.2, 4)))/TB'"
	}
	$blur = if ($tree[$s]) { 'fps=60' } else { 'fps=240,tmix=frames=3,fps=60' } # the slow clips have the frames for real motion blur
	$look = if ($tree[$s]) { 'null' } elseif ($grade[$s]) { $grade[$s] } else { 'eq=contrast=1.04:saturation=1.06' }
	while (@($running | Where-Object { -not $_.HasExited }).Count -ge 4) { Start-Sleep -Milliseconds 100 }
	$filter = "setpts=$pace,$blur,tpad=stop_mode=clone:stop_duration=2,trim=end_frame=$n,setpts=PTS-STARTPTS,$look,setsar=1"
	$look = '-vf', "`"$filter`""
	if ($Tall -and $s -eq 'attack') { # the vertical film has no room for the game's buttons: the one that counts is taken from the wide take
		$look = '-ss', $late, '-i', "`"$Clips\attack.mp4`"", '-filter_complex', "`"[0]$filter[a];[1]$filter,crop=306:114:1038:962,scale=916:-2:flags=lanczos[b];[a][b]overlay=(W-w)/2:H*0.7`""
	}
	$job = Start-Process ffmpeg -ArgumentList (@('-v', 'error', '-y', '-ss', $late, '-i', "`"$file`"") + $look + @('-an') + $code + "`"$work\$s.mp4`"") -PassThru -NoNewWindow
	$null = $job.Handle # keeps the exit code readable
	$running += $job
}
foreach ($job in $running) { $job.WaitForExit(); if ($job.ExitCode) { throw 'a clip failed' } }
if ($wanted -contains 'boss' -and -not $Part) { # its last picture breaks like dry ground
	$broken = "$Captions\$(if ($Tall) { 'tall_' })broken.png"
	ffmpeg -v error -y -i "$work\boss.mp4" -vf "select='eq(n,$($count.boss - 1))'" -frames:v 1 $broken
	if ($LASTEXITCODE) { throw 'no last picture of boss' }
	& "$PSScriptRoot\draw.ps1" -Out $Captions -Only shatter -Tall:$Tall | Out-Null
}
# The flight through a cut: slow, then faster and faster up to the cut, and out of that speed into the next picture. Drawn eight
# times for every frame, for the blur. Where a picture is smaller than the film, its mirror images lie round it.
$W, $H = if ($Tall) { 1080, 1920 } else { 1920, 1080 }
$names = @($take.Keys)
function Fly($s, $first, $long, $scale, $small) { # frames; `scale` is of the time k, 0 to 1
	$n = $count[$s] + [int]$before[$s] + [int]$after[$s]
	$end = $first + $long
	$zoom = $scale.Replace('k', "(n/$($long * 8))")
	$tile = if ($small) { "split=3[m0][m1][m2];[m1]hflip,split[l][r];[l][m0][r]hstack=3,split=3[row][u][d];[u]vflip[uu];[d]vflip[dd];[m2]nullsink;[uu][row][dd]vstack=3," } else { "" }
	$g = @(
		"[0]split=3[a][b][c]"
		"[a]trim=end_frame=$first,setpts=PTS-STARTPTS[a1]"
		"[b]trim=start_frame=${first}:end_frame=$end,setpts=PTS-STARTPTS,${tile}fps=480,scale=w='2*ceil(iw*$zoom/2)':h='2*ceil(ih*$zoom/2)':eval=frame:flags=bilinear,crop=${W}:${H}:'(iw-ow)/2':'(ih-oh)/2',tmix=frames=8,fps=60,trim=end_frame=$long,setsar=1[b1]"
		"[c]trim=start_frame=$end,setpts=PTS-STARTPTS[c1]"
		$(if ($first -eq 0) { "[a1]nullsink;[b1][c1]concat=n=2[v]" } elseif ($end -ge $n) { "[c1]nullsink;[a1][b1]concat=n=2[v]" } else { "[a1][b1][c1]concat=n=3[v]" })
	)
	[IO.File]::WriteAllText($graph, $g -join ";`n")
	ffmpeg -v error -y -i "$work\$s.mp4" -/filter_complex $graph -map '[v]' -frames:v $n @code "$work\fly.mp4"
	if ($LASTEXITCODE) { throw "flight of $s failed" }
	Move-Item "$work\fly.mp4" "$work\$s.mp4" -Force
}
foreach ($s in @($fly.Keys | Where-Object { $todo -contains $_ -and $wanted -contains $names[$names.IndexOf($_) + 1] })) {
	$next = $names[$names.IndexOf($s) + 1]
	$go, $come = [int]($DEPART * 60), [int]($ARRIVE * 60)
	$n = $count[$s] + [int]$before[$s]
	$a, $b = if ($fly[$s] -gt 0) { 2.6, 0.42 } else { 0.42, 2.6 }
	Fly $s ($n - $go) $go "pow($a,pow(k,3.2))" ($a -lt 1)
	Fly $next 0 $come "pow($b,pow(max(0,1-k),3.6))" ($b -lt 1)
}
# The clips lie in the green and the blue chamber, move with them and are as large as they are: the same path as in Tree.luau.
foreach ($s in @($tree.Keys | Where-Object { $todo -contains $_ })) {
	$from, $to, $ax, $ay, $ar, $bx, $by, $br = $tree[$s]
	$px, $long = if ($Tall) { (1920 / 800), 800 } else { 1.5, 1280 }
	$across = $long * [math]::Sqrt(1 + 81 / 256) * 1.06
	$na, $nb = ($across / ($ar * 1.68)), ($across / ($br * 1.68))
	# The filmed arc is even; here it starts slowly, is fastest half way between the chambers and comes to rest slowly.
	$fast = $count[$s] * 8 # drawn eight times for every frame, for the blur
	$u = "(n/$fast)"
	$way = "if(lt($u,0.5),0.5*pow(2*$u,$EASE),1-0.5*pow(max(0,2-2*$u),$EASE))"
	$back = "if(lt(ld(1),0.5),0.5*pow(2*max(0,ld(1)),1/$EASE),1-0.5*pow(max(0,2-2*ld(1)),1/$EASE))"
	$file = if ($Tall) { "$Clips\tall_$s.mp4" } else { "$Clips\$s.mp4" }
	$slow = [double](ffprobe -v error -show_entries format=duration -of csv=p=0 $file)
	ffmpeg -v error -y -i $file -vf "setpts='st(1,(PTS-STARTPTS)*TB/$slow);($back)*$($count[$s] / 60)/TB',fps=480,tpad=stop_mode=clone:stop_duration=2,trim=end_frame=$fast,setpts=PTS-STARTPTS,setsar=1" -an -c:v libx264 -preset veryfast -crf 10 -pix_fmt yuv420p -r 480 "$work\$s.mp4"
	if ($LASTEXITCODE) { throw "$s failed" }
	# the arc of Tree.luau
	$far = [math]::Sqrt(($bx - $ax) * ($bx - $ax) + ($by - $ay) * ($by - $ay))
	$w0, $w1, $rho2 = (1000 / $na), (1000 / $nb), (2 * 1000 / 0.62 / $far)
	$square = $rho2 * $rho2 * $far * $far
	$b0 = ($w1 * $w1 - $w0 * $w0 + $square) / (2 * $w0 * $rho2 * $far)
	$b1 = ($w1 * $w1 - $w0 * $w0 - $square) / (2 * $w1 * $rho2 * $far)
	$r0, $r1 = (-[math]::Log($b0 + [math]::Sqrt($b0 * $b0 + 1))), (-[math]::Log($b1 + [math]::Sqrt($b1 * $b1 + 1)))
	$set = "st(0,$way);st(2,$([math]::Round($r0, 6))+($([math]::Round($r1 - $r0, 6)))*ld(0))"
	$t = 'ld(0)'
	$zoomed = "$([math]::Round($na / [math]::Cosh($r0), 7))*cosh(ld(2))"
	$gone = "($([math]::Round($w0 / $rho2 / $far * [math]::Cosh($r0), 7))*tanh(ld(2))-($([math]::Round($w0 / $rho2 / $far * [math]::Sinh($r0), 7))))"
	function Lay($x, $y, $r) {
		$tallest = [math]::Max($H, 0)
		$need = [math]::Round(2 * $r * 0.84 * $px * 1.12 / [math]::Min($W, $H), 6) # of the picture, to fill the chamber
		$size = "min(1,$need*($zoomed)*(1+0.6*sin(PI*$t)))" # larger than its chamber on the way, where the filmed tree may be a little behind
		"scale=w='$set;2*ceil($W*$size/2)':h='$set;2*ceil($H*$size/2)':eval=frame", "x='$set;(W-w)/2+if(gt($need*($zoomed),1),0,($x-($ax+$($bx - $ax)*$gone))*$px*($zoomed))':y='$set;(H-h)/2+if(gt($need*($zoomed),1),0,($y-($ay+$($by - $ay)*$gone))*$px*($zoomed))'"
	}
	$sa, $pa = Lay $ax $ay $ar
	$sb, $pb = Lay $bx $by $br
	$skipA = $count[$from] + [int]$before[$from]
	$g = @(
		"[1]trim=start_frame=$skipA,setpts=PTS-STARTPTS,tpad=stop_mode=clone:stop_duration=2,trim=end_frame=$($count[$s]),fps=480,$sa[A]"
		"[2]trim=end_frame=$over,setpts=PTS-STARTPTS,tpad=start_mode=clone:start_duration=$([math]::Round(($count[$s] - $over) / 60, 5)),trim=end_frame=$($count[$s]),fps=480,$sb[B]"
		"color=black:s=${W}x${H}:r=480[base]"
		"[base][A]overlay=${pa}:eval=frame:enable='$set;lt($t,0.75)'[x]"
		"[x][B]overlay=${pb}:eval=frame:enable='$set;gt($t,0.25)'[y]"
		"[0]split=3[t0][t1][t2]"
		"[t1]format=rgba,colorkey=0x00FF00:0.36:0.12,alphaextract,format=gray[m1]"
		"[t2]format=rgba,colorkey=0x0000FF:0.36:0.12,alphaextract,format=gray[m2]"
		"[m1][m2]blend=all_mode=darken[m]"
		"[t0]format=rgba[c];[c][m]alphamerge[T]"
		"[y][T]overlay=shortest=1,tmix=frames=8,fps=60,setsar=1[v]"
	)
	[IO.File]::WriteAllText($graph, $g -join ";`n")
	ffmpeg -v error -y -i "$work\$s.mp4" -i "$work\$from.mp4" -i "$work\$to.mp4" -/filter_complex $graph -map '[v]' -frames:v $count[$s] @code "$work\${s}_laid.mp4"
	if ($LASTEXITCODE) { throw "$s failed" }
}
if ($Keep) { New-Item -ItemType File -Force "$work\made" | Out-Null }
$in = @(); $f = @(); $n = 0
foreach ($s in $wanted) {
	$in += '-i', $(if ($tree[$s]) { "$work\${s}_laid.mp4" } else { "$work\$s.mp4" })
	$f += "[$n]trim=start_frame=$([int]$before[$s]):end_frame=$([int]$before[$s] + $count[$s]),setpts=PTS-STARTPTS[v$n]"
	$n++
}
$f += ((0..($n - 1) | ForEach-Object { "[v$_]" }) -join '') + "concat=n=${n}:v=1:a=0[p0]"
$last = 'p0'
if ($Part) {
	[IO.File]::WriteAllText($graph, $f -join ";`n")
	ffmpeg -v error -y @in -/filter_complex $graph -map "[p0]" @code $Out
	Remove-Item $work -Recurse
	return
}
foreach ($l in $layers) {
	$in += "-framerate", "60", "-i", "$Captions\$(if ($Tall) { "tall_" })$($l[0])\%03d.png"
	$f += "[$n]setpts=PTS+$($l[1])/60/TB[l$n]"
	$f += "[$last][l$n]overlay=eof_action=pass[o$n]"
	$last = "o$n"
	$n++
}
if ($words.Count) {
	$i = 0
	foreach ($w in $words) {
		$i++
		$from = [math]::Round($w[1], 3)
		$long = [math]::Round($w[2] - $w[1], 3)
		$in += '-loop', '1', '-framerate', '60', '-t', "$long", '-i', "$Captions\$($w[0]).png"
		$size = 'if(lt(t,0.12),0.5+5*t,if(lt(t,0.24),1.1-0.8333*(t-0.12),1))' # springs open, a little too large at first
		$fade = if ($w[2] -ge $total) { '' } else { ",fade=t=out:st=$([math]::Round($long - 0.1, 3)):d=0.1:alpha=1" }
		$f += "[$n]format=rgba$fade,scale=w='2*trunc(iw*$zoom*$size/2)':h='2*trunc(ih*$zoom*$size/2)':eval=frame,setpts=PTS+$from/TB[c$i]"
		$f += "[$last][c$i]overlay=x='(W-w)/2':y='H*$($w[3])-h/2':eof_action=pass[p$i]"
		$last = "p$i"
		$n++
	}
}
$in += '-i', $wav
$f += "[$n]volume=${gain}dB,alimiter=limit=0.8:level=0,aresample=48000[sound]"
[IO.File]::WriteAllText($graph, $f -join ";`n")
ffmpeg -v error -y @in -/filter_complex $graph -map "[$last]" -map '[sound]' -frames:v $frames -c:v libx264 -preset $(if ($Keep) { "veryfast" } else { "medium" }) -crf $Crf -pix_fmt yuv420p -r 60 -c:a aac -b:a 256k -movflags +faststart $Out
if ($LASTEXITCODE) { throw 'picture failed' }
if (-not $Keep) { Remove-Item $work -Recurse }
$end = Get-Loudness $Out
"$frames frames, $total s, $($end[0]) LUFS, peak $($end[1]) dB"
$at.GetEnumerator() | Sort-Object Value | ForEach-Object { '{0} {1:n2}' -f $_.Key, $_.Value }
