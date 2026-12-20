param([int]$DiskNumber = -1, [string]$Tag = 'card', [string]$ExpectedUuid = '')   # both required: pass the number of the disk and the filesystem UUID you confirmed
$ErrorActionPreference = 'Stop'
$log = "$env:TEMP\earlysense-work\write-$Tag.log"
function L($m) { $t = "$(Get-Date -Format HH:mm:ss) $m"; Add-Content -Path $log -Value $t; Write-Host $t }
Set-Content -Path $log -Value ''
$img = 'C:\path\to\project\golden\antix-box-golden-2026-12-15-clean.img'
$expectedHash = 'a9ddcf85460d4f0f1bf744f1d9473f63ae444313c936e1a3e88d7b0a7b98dcb7'
try {
  if ($DiskNumber -lt 0 -or $ExpectedUuid -eq '') { throw 'DiskNumber and ExpectedUuid are required' }
  $n = $DiskNumber
  $d = Get-Disk -Number $n
  $imgLen = (Get-Item $img).Length
  if ($d.BusType -ne 'USB' -or $d.IsSystem -or $d.IsBoot -or $d.FriendlyName -notlike 'FNK TECH*' -or $d.Size -lt $imgLen -or $d.Size -gt 40GB) { throw "Safety check failed for disk $n ($($d.FriendlyName), $($d.BusType), $($d.Size))" }
  L "Target OK: disk $n $($d.FriendlyName), $($d.Size) bytes; image $imgLen bytes"

  # the card must still be the one the user confirmed (filesystem UUID), not another card
  $fs0 = New-Object IO.FileStream("\\.\PhysicalDrive$n", [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite, 4096)
  $mbr = New-Object byte[] 512; [void]$fs0.Read($mbr, 0, 512)
  [void]$fs0.Seek([long][BitConverter]::ToUInt32($mbr, 454) * 512 + 1024, [IO.SeekOrigin]::Begin)
  $sb = New-Object byte[] 1024; [void]$fs0.Read($sb, 0, 1024); $fs0.Dispose()
  $uuid = [Guid]::new([byte[]]$sb[0x68..0x77]).ToString()
  if ($uuid -ne $ExpectedUuid) { throw "Card changed: filesystem UUID $uuid is not the confirmed $ExpectedUuid" }
  L "Card identity confirmed (UUID $uuid)"

  Clear-Disk -Number $n -RemoveData -RemoveOEM -Confirm:$false
  L 'Disk cleared (partition table removed, Windows will not interfere)'

  $src = [IO.File]::OpenRead($img)
  $dst = New-Object IO.FileStream("\\.\PhysicalDrive$n", [IO.FileMode]::Open, [IO.FileAccess]::Write, [IO.FileShare]::ReadWrite, 1MB)
  $buf = New-Object byte[] (4MB)
  [long]$done = 0; [long]$last = 0
  while (($r = $src.Read($buf, 0, $buf.Length)) -gt 0) {
    $w = $r; if ($r % 512 -ne 0) { $w = $r + (512 - ($r % 512)); [Array]::Clear($buf, $r, $w - $r) }
    $dst.Write($buf, 0, $w)
    $done += $r
    if (($done - $last) -ge 1GB) { L ("Written {0} / {1} MB" -f [math]::Round($done/1MB), [math]::Round($imgLen/1MB)); $last = $done }
  }
  $src.Dispose()
  L "Image written ($done bytes). Zeroing the rest of the card..."
  $zero = New-Object byte[] (4MB)
  [long]$pos = $done
  while ($pos -lt $d.Size) {
    $n2 = [int][math]::Min([long]$zero.Length, $d.Size - $pos)
    $dst.Write($zero, 0, $n2); $pos += $n2
  }
  $dst.Flush(); $dst.Dispose()
  L "Tail zeroed: $($d.Size - $done) bytes"

  L 'Verifying: reading the card back...'
  $rd = New-Object IO.FileStream("\\.\PhysicalDrive$n", [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite, 1MB)
  $sha = [Security.Cryptography.SHA256]::Create()
  [long]$left = $imgLen; [long]$rdone = 0; [long]$lastr = 0
  while ($left -gt 0) {
    $want = [int][math]::Min([long]$buf.Length, $left)
    $got = $rd.Read($buf, 0, $want)
    if ($got -le 0) { throw "Read-back ended early at $rdone" }
    [void]$sha.TransformBlock($buf, 0, $got, $null, 0)
    $left -= $got; $rdone += $got
    if (($rdone - $lastr) -ge 2GB) { L ("Verified {0} / {1} MB" -f [math]::Round($rdone/1MB), [math]::Round($imgLen/1MB)); $lastr = $rdone }
  }
  [void]$sha.TransformFinalBlock($buf, 0, 0)
  $h = ($sha.Hash | ForEach-Object { $_.ToString('x2') }) -join ''
  L "Card SHA256 (first $imgLen bytes): $h"
  $tailOk = $true; [long]$tleft = $d.Size - $imgLen
  while ($tleft -gt 0) {
    $want = [int][math]::Min([long]$buf.Length, $tleft)
    $got = $rd.Read($buf, 0, $want); if ($got -le 0) { break }
    for ($i = 0; $i -lt $got; $i++) { if ($buf[$i] -ne 0) { $tailOk = $false; break } }
    $tleft -= $got
  }
  $rd.Dispose()
  L "Tail all zeros: $tailOk"
  if ($h -eq $expectedHash -and $tailOk) { L 'CARD OK - matches the image, tail wiped' } else { L 'CARD MISMATCH' }
} catch {
  L "ERROR: $($_.Exception.Message)"
}
L 'END'
