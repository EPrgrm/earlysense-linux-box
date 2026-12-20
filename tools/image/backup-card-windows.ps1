$ErrorActionPreference = 'Stop'
$log = '$env:TEMP\earlysense-work\backup-cf.log'
function L($m) { $t = "$(Get-Date -Format HH:mm:ss) $m"; Add-Content -Path $log -Value $t; Write-Host $t }
Set-Content -Path $log -Value ''
try {
  $n = 2
  $outDir = 'C:\path\to\project\backup'
  New-Item -ItemType Directory -Force $outDir | Out-Null
  $out = Join-Path $outDir 'cf-original-apacer16gb.img'
  $d = Get-Disk -Number $n
  if ($d.BusType -ne 'USB' -or $d.IsSystem -or $d.IsBoot -or $d.FriendlyName -notlike 'FNK TECH*' -or $d.Size -ne 16391340032) { throw "Safety check failed ($($d.FriendlyName), $($d.BusType), $($d.Size))" }
  L "Source OK: disk $n $($d.FriendlyName) $($d.Size) bytes (READ ONLY)"
  $src = New-Object IO.FileStream("\\.\PhysicalDrive$n", [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite, 1MB)
  $dst = [IO.File]::Create($out)
  $sha = [Security.Cryptography.SHA256]::Create()
  $buf = New-Object byte[] (4MB)
  $left = $d.Size; $done = 0; $last = 0
  while ($left -gt 0) {
    $want = [int][math]::Min([long]$buf.Length, [long]$left)
    $got = $src.Read($buf, 0, $want)
    if ($got -le 0) { throw "Unexpected end of device at $done bytes" }
    $dst.Write($buf, 0, $got)
    [void]$sha.TransformBlock($buf, 0, $got, $null, 0)
    $left -= $got; $done += $got
    if (($done - $last) -ge 1GB) { L ("Copied {0} / {1} MB" -f [math]::Round($done/1MB), [math]::Round($d.Size/1MB)); $last = $done }
  }
  [void]$sha.TransformFinalBlock($buf, 0, 0)
  $dst.Flush(); $dst.Dispose(); $src.Dispose()
  $h1 = ($sha.Hash | ForEach-Object { $_.ToString('x2') }) -join ''
  L "Device SHA256: $h1"
  $h2 = (Get-FileHash $out -Algorithm SHA256).Hash.ToLower()
  L "File   SHA256: $h2"
  Set-Content -Path "$out.sha256" -Value "$h2  cf-original-apacer16gb.img"
  if ($h1 -eq $h2) { L 'BACKUP OK' } else { L 'BACKUP MISMATCH' }
} catch {
  L "ERROR: $($_.Exception.Message)"
}
L 'END'
