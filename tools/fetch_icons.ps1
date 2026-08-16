# 从 lib/core/icons.dart 提取图标清单，下载 twemoji PNG 到 assets/icons/
# 用法：pwsh tools/fetch_icons.ps1
function Get-Filename([string]$emoji) {
  $hex = @()
  $i = 0
  while ($i -lt $emoji.Length) {
    $cp = [char]::ConvertToUtf32($emoji, $i)
    $i += if ($cp -gt 0xFFFF) { 2 } else { 1 }
    if ($cp -ne 0xFE0F) { $hex += $cp.ToString('x') }
  }
  return ($hex -join '') + '.png'
}

function Is-EmojiStr([string]$s) {
  if ($s.Length -eq 0 -or $s.Length -gt 8) { return $false }
  $i = 0
  while ($i -lt $s.Length) {
    $cp = [char]::ConvertToUtf32($s, $i)
    $i += if ($cp -gt 0xFFFF) { 2 } else { 1 }
    $ok = ($cp -ge 0x1F000 -and $cp -le 0x1FAFF) -or
          ($cp -ge 0x2000 -and $cp -lt 0x3000) -or
          ($cp -ge 0x2190 -and $cp -le 0x23FF) -or
          ($cp -ge 0x2600 -and $cp -le 0x27BF) -or
          ($cp -ge 0x2B00 -and $cp -le 0x2BFF) -or
          $cp -eq 0xFE0F
    if (-not $ok) { return $false }
  }
  return $true
}

$base = 'https://cdn.jsdelivr.net/gh/twitter/twemoji@14.0.2/assets/72x72/'
$src = Get-Content 'lib\core\icons.dart' -Raw -Encoding UTF8
$candidates = [regex]::Matches($src, "'([^']*)'") | ForEach-Object { $_.Groups[1].Value }
$emojis = $candidates | Where-Object { Is-EmojiStr $_ } | Select-Object -Unique
New-Item -ItemType Directory -Force -Path 'assets\icons' | Out-Null

$fail = @()
$ok = 0
foreach ($e in $emojis) {
  $name = Get-Filename $e
  $dest = Join-Path 'assets\icons' $name
  if ((Test-Path $dest) -and (Get-Item $dest).Length -gt 0) { $ok++; continue }
  try {
    Invoke-WebRequest -Uri ($base + $name) -OutFile $dest -TimeoutSec 20 -Headers @{ 'User-Agent' = 'Mozilla/5.0' } | Out-Null
    if ((Get-Item $dest).Length -gt 0) { $ok++ } else { $fail += "$e ($name)" }
  } catch { $fail += "$e ($name)" }
}
"done: $ok/$($emojis.Count) icons in assets/icons/"
if ($fail.Count -gt 0) { "failed:"; $fail | ForEach-Object { "  $_" } }
