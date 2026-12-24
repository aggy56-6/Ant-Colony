# Minimal stdio client for Roblox Studio's MCP server.
# -Calls: path to a JSON file holding an array of { "name": ..., "arguments": {...} }. Without it, only lists the tools.
param([string]$Calls, [int]$TimeoutSec = 40, [string]$Place = "")
$ErrorActionPreference = 'Stop'
$info = New-Object System.Diagnostics.ProcessStartInfo
$info.FileName = 'cmd.exe'
$info.Arguments = '/c cd /d %LOCALAPPDATA%\Roblox && .\mcp.bat'
$info.UseShellExecute = $false
$info.CreateNoWindow = $true
$info.RedirectStandardInput = $true
$info.RedirectStandardOutput = $true
$info.StandardOutputEncoding = [Text.Encoding]::UTF8
$p = [Diagnostics.Process]::Start($info)
$utf8 = New-Object System.Text.UTF8Encoding($false)
$script:id = 0
function Send-Line($o) {
	$bytes = $utf8.GetBytes(($o | ConvertTo-Json -Depth 20 -Compress) + "`n")
	$p.StandardInput.BaseStream.Write($bytes, 0, $bytes.Length)
	$p.StandardInput.BaseStream.Flush()
}
function Invoke-Rpc($method, $params) {
	$script:id++
	$mine = $script:id
	Send-Line @{ jsonrpc = '2.0'; id = $mine; method = $method; params = $params }
	$until = (Get-Date).AddSeconds($TimeoutSec)
	while ($true) {
		$task = $p.StandardOutput.ReadLineAsync()
		$left = [int][math]::Max(1, ($until - (Get-Date)).TotalMilliseconds)
		if (-not $task.Wait($left)) { throw "$method $($params.name) (call $mine) timed out" }
		if ($null -eq $task.Result) { throw "server closed during $method" }
		try { $m = $task.Result | ConvertFrom-Json } catch { continue }
		if ($m.id -eq $mine -and -not $m.method) { return $m }
	}
}
try {
	$r = Invoke-Rpc 'initialize' @{ protocolVersion = '2024-11-05'; capabilities = @{}; clientInfo = @{ name = 'local-client'; version = '1.0' } }
	"server: $($r.result.serverInfo.name) $($r.result.serverInfo.version)"
	Send-Line @{ jsonrpc = '2.0'; method = 'notifications/initialized' }
	$studio = $null
	if ($Place) {
		for ($i = 0; $i -lt 20 -and -not $studio; $i++) {
			$text = (Invoke-Rpc 'tools/call' @{ name = 'list_roblox_studios'; arguments = @{} }).result.content[0].text
			try { $studio = ($text | ConvertFrom-Json).studios | Where-Object { "$($_.placeId)" -eq $Place -or $_.name -eq $Place } | Select-Object -First 1 -ExpandProperty id } catch {}
			if (-not $studio) { Start-Sleep -Milliseconds 500 }
		}
		if (-not $studio) { throw "place $Place is not open in Studio: $text" }
	}
	if ($Calls) {
		foreach ($c in (Get-Content -Raw -Encoding UTF8 $Calls | ConvertFrom-Json)) {
			"--- $($c.name)"; if ($c.arguments.studio_id -eq 'AUTO') { $c.arguments.studio_id = $studio }
			Invoke-Rpc 'tools/call' @{ name = $c.name; arguments = $c.arguments } | ConvertTo-Json -Depth 20
		}
	} else {
		foreach ($t in (Invoke-Rpc 'tools/list' @{}).result.tools) {
			"## $($t.name): $($t.description)"
			"   $($t.inputSchema | ConvertTo-Json -Depth 12 -Compress)"
		}
	}
} finally {
	try { $p.StandardInput.Close() } catch {}
	if (-not $p.WaitForExit(3000)) { taskkill /PID $p.Id /T /F | Out-Null }
}
