# Draws the trailer's captions as transparent pictures, in the game's title font and gold.
#   captions.ps1 -Out <folder>
param([string]$Out)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
New-Item -ItemType Directory -Force $Out | Out-Null
$font = Get-ChildItem "$env:LOCALAPPDATA\Roblox\Versions\*\content\fonts\FredokaOne-Regular.ttf" | Select-Object -Last 1
$fonts = New-Object Drawing.Text.PrivateFontCollection
$fonts.AddFontFile($font.FullName)
function Draw([string]$name, [string]$text, [int]$size, [int]$edge) {
	$path = New-Object Drawing.Drawing2D.GraphicsPath
	$middle = New-Object Drawing.StringFormat ([Drawing.StringFormat]::GenericTypographic)
	$middle.Alignment = 'Center'
	$path.AddString($text, $fonts.Families[0], 0, $size, (New-Object Drawing.PointF 0, 0), $middle)
	$box = $path.GetBounds()
	$pad = $edge + 14
	$move = New-Object Drawing.Drawing2D.Matrix
	$move.Translate($pad - $box.X, $pad - $box.Y)
	$path.Transform($move)
	$w = [int][math]::Ceiling($box.Width + 2 * $pad); $h = [int][math]::Ceiling($box.Height + 2 * $pad + 10)
	$w += $w % 2; $h += $h % 2
	$bmp = New-Object Drawing.Bitmap $w, $h, ([Drawing.Imaging.PixelFormat]::Format32bppArgb)
	$g = [Drawing.Graphics]::FromImage($bmp)
	$g.SmoothingMode = 'AntiAlias'
	$dark = New-Object Drawing.Pen ([Drawing.Color]::FromArgb(255, 48, 26, 14)), ($edge * 2)
	$dark.LineJoin = 'Round'
	$drop = $path.Clone(); $down = New-Object Drawing.Drawing2D.Matrix; $down.Translate(0, 9); $drop.Transform($down)
	$g.DrawPath($dark, $drop); $g.DrawPath($dark, $path)
	$gold = New-Object Drawing.Drawing2D.LinearGradientBrush ([Drawing.RectangleF]::new($pad, $pad - 1, $box.Width, $box.Height + 2)), ([Drawing.Color]::Gold), ([Drawing.Color]::Orange), 75
	$mix = New-Object Drawing.Drawing2D.ColorBlend 3
	$mix.Colors = [Drawing.Color]::FromArgb(255, 244, 120), [Drawing.Color]::FromArgb(255, 210, 60), [Drawing.Color]::FromArgb(255, 150, 36)
	$mix.Positions = 0, 0.5, 1
	$gold.InterpolationColors = $mix
	$g.FillPath($gold, $path)
	$bmp.Save("$Out\$name.png", [Drawing.Imaging.ImageFormat]::Png)
	$g.Dispose(); $bmp.Dispose()
	"$name ${w}x$h"
}
foreach ($word in 'BUILD', 'GROW', 'HATCH', 'COMPETE', 'FIGHT', 'PROSPER', 'SURVIVE') { Draw $word.ToLower() $word 210 15 }
Draw 'name' "Build an`nAnt Colony!" 225 18
Draw 'name_tall' "Build an`nAnt`nColony!" 290 22
Draw 'play' 'Play now' 130 11