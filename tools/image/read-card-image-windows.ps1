$ErrorActionPreference = 'Stop'
$log = '$env:TEMP\earlysense-work\golden-image.log'
function L($m) { $t = "$(Get-Date -Format HH:mm:ss) $m"; Add-Content -Path $log -Value $t; Write-Host $t }
Set-Content -Path $log -Value ''
try {
  $n = 1
  $outDir = 'C:\path\to\project\golden'
  New-Item -ItemType Directory -Force $outDir | Out-Null
  $out = Join-Path $outDir 'antix-box-golden-2026-12-15.img'
  $d = Get-Disk -Number $n
  if ($d.BusType -ne 'USB' -or $d.IsSystem -or $d.IsBoot -or $d.FriendlyName -notlike 'FNK TECH*' -or $d.Size -ne 16391340032) { throw "Safety check failed ($($d.FriendlyName), $($d.BusType), $($d.Size))" }
  L "Source OK: disk $n $($d.FriendlyName) $($d.Size) bytes (READ ONLY)"

  $src = New-Object IO.FileStream("\\.\PhysicalDrive$n", [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite, 1MB)
  # partition table: read sector 0, take partition 1
  $mbr = New-Object byte[] 512
  $r = $src.Read($mbr, 0, 512)
  if ($mbr[510] -ne 0x55 -or $mbr[511] -ne 0xAA) { throw "No MBR signature" }
  $ptype = $mbr[450]
  $startLba = [BitConverter]::ToUInt32($mbr, 454)
  $sectors = [BitConverter]::ToUInt32($mbr, 458)
  $endBytes = ([long]$startLba + [long]$sectors) * 512
  L ("Partition 1: type 0x{0:X2}, start LBA {1}, {2} sectors -> image length {3} bytes" -f $ptype, $startLba, $sectors, $endBytes)
  if ($ptype -ne 0x83) { throw "Partition 1 is not a Linux partition (type $ptype)" }
  if ($endBytes -gt $d.Size) { throw "Partition goes beyond the disk" }
  [void]$src.Seek(0, [IO.SeekOrigin]::Begin)

  $dst = [IO.File]::Create($out)
  $sha = [Security.Cryptography.SHA256]::Create()
  $buf = New-Object byte[] (4MB)
  [long]$left = $endBytes; [long]$done = 0; [long]$last = 0
  while ($left -gt 0) {
    $want = [int][math]::Min([long]$buf.Length, $left)
    $got = $src.Read($buf, 0, $want)
    if ($got -le 0) { throw "Unexpected end of device at $done bytes" }
    $dst.Write($buf, 0, $got)
    [void]$sha.TransformBlock($buf, 0, $got, $null, 0)
    $left -= $got; $done += $got
    if (($done - $last) -ge 1GB) { L ("Copied {0} / {1} MB" -f [math]::Round($done/1MB), [math]::Round($endBytes/1MB)); $last = $done }
  }
  [void]$sha.TransformFinalBlock($buf, 0, 0)
  $dst.Flush(); $dst.Dispose(); $src.Dispose()
  $h1 = ($sha.Hash | ForEach-Object { $_.ToString('x2') }) -join ''
  L "Device SHA256 (first $endBytes bytes): $h1"
  $h2 = (Get-FileHash $out -Algorithm SHA256).Hash.ToLower()
  L "File   SHA256: $h2"
  Set-Content -Path "$out.sha256" -Value "$h2  antix-box-golden-2026-12-15.img"
  Set-Content -Path "$out.info.txt" -Value @("length_bytes=$endBytes", "partition1_start_lba=$startLba", "partition1_sectors=$sectors", "partition1_type=0x$('{0:X2}' -f $ptype)", "sha256=$h2")
  if ($h1 -eq $h2) { L 'IMAGE OK' } else { L 'IMAGE MISMATCH' }
} catch {
  L "ERROR: $($_.Exception.Message)"
}
L 'END'
