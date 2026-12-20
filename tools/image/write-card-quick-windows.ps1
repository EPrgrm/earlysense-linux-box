param(
  [int]$DiskNumber = -1,
  [string]$Tag = 'card3',
  [string]$ExpectedUuid = '',
  [string]$ImagePath = 'C:\path\to\project\golden\antix-box-golden-2026-12-15-clean.img',
  [string]$ExpectedHash = 'a9ddcf85460d4f0f1bf744f1d9473f63ae444313c936e1a3e88d7b0a7b98dcb7',
  [string]$TargetPath = '',          # testing only: write to a plain file instead of a physical disk
  [switch]$InjectCorruption          # testing only: flip one byte on the target before verifying
)
$ErrorActionPreference = 'Stop'
$log = "$env:TEMP\earlysense-work\write-$Tag.log"
function L($m) { $t = "$(Get-Date -Format HH:mm:ss) $m"; Add-Content -Path $log -Value $t; Write-Host $t }
Set-Content -Path $log -Value ''
$MiB = 1048576
try {
  $imgLen = (Get-Item $ImagePath).Length
  if ($TargetPath -eq '') {
    if ($DiskNumber -lt 0 -or $ExpectedUuid -eq '') { throw 'DiskNumber and ExpectedUuid are required' }
    $n = $DiskNumber
    $d = Get-Disk -Number $n
    if ($d.BusType -ne 'USB' -or $d.IsSystem -or $d.IsBoot -or $d.FriendlyName -notlike 'FNK TECH*' -or $d.Size -lt $imgLen -or $d.Size -gt 40GB) { throw "Safety check failed for disk $n ($($d.FriendlyName), $($d.BusType), $($d.Size))" }
    $diskSize = [long]$d.Size
    L "Target OK: disk $n $($d.FriendlyName), $diskSize bytes; image $imgLen bytes"
    $fs0 = New-Object IO.FileStream("\\.\PhysicalDrive$n", [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite, 4096)
    $mbr = New-Object byte[] 512; [void]$fs0.Read($mbr, 0, 512)
    [void]$fs0.Seek([long][BitConverter]::ToUInt32($mbr, 454) * 512 + 1024, [IO.SeekOrigin]::Begin)
    $sb = New-Object byte[] 1024; [void]$fs0.Read($sb, 0, 1024); $fs0.Dispose()
    $uuid = [Guid]::new([byte[]]$sb[0x68..0x77]).ToString()
    if ($uuid -ne $ExpectedUuid) { throw "Card changed: filesystem UUID $uuid is not the confirmed $ExpectedUuid" }
    L "Card identity confirmed (UUID $uuid)"
    Clear-Disk -Number $n -RemoveData -RemoveOEM -Confirm:$false
    L 'Disk cleared (partition table removed, Windows will not interfere)'
    $devPath = "\\.\PhysicalDrive$n"
  } else {
    $diskSize = $imgLen + 8 * $MiB
    $devPath = $TargetPath
    [IO.File]::WriteAllBytes($TargetPath, (New-Object byte[] 1))   # create
    $tmp = [IO.File]::Open($TargetPath, 'Open', 'Write'); $tmp.SetLength($diskSize); $tmp.Dispose()
    # fill with garbage so that "tail zeroing" is really tested
    $rnd = New-Object byte[] $MiB; (New-Object Random 5).NextBytes($rnd)
    $tmp = [IO.File]::Open($TargetPath, 'Open', 'Write'); $tmp.Seek($imgLen, 'Begin') | Out-Null; for ($i = 0; $i -lt 8; $i++) { $tmp.Write($rnd, 0, $MiB) }; $tmp.Dispose()
    L "TEST MODE: target file $TargetPath ($diskSize bytes)"
  }

  # ---------------------------------------------------------------- write, remembering the hash of every non-empty 1 MiB chunk
  $chunkSha = [Security.Cryptography.SHA256]::Create()
  $fullSha = [Security.Cryptography.SHA256]::Create()
  $zeroB64 = [Convert]::ToBase64String($chunkSha.ComputeHash((New-Object byte[] $MiB)))
  $chunks = New-Object System.Collections.Generic.List[object]
  $src = [IO.File]::OpenRead($ImagePath)
  if ($TargetPath -eq '') { $dst = New-Object IO.FileStream($devPath, [IO.FileMode]::Open, [IO.FileAccess]::Write, [IO.FileShare]::ReadWrite, 1MB) }
  else { $dst = [IO.File]::Open($devPath, 'Open', 'Write') }
  $buf = New-Object byte[] (4 * $MiB)
  [long]$done = 0; [long]$last = 0; [long]$idx = 0
  while (($r = $src.Read($buf, 0, $buf.Length)) -gt 0) {
    [void]$fullSha.TransformBlock($buf, 0, $r, $null, 0)
    for ($o = 0; $o -lt $r; $o += $MiB) {
      $len = [math]::Min($MiB, $r - $o)
      $h = [Convert]::ToBase64String($chunkSha.ComputeHash($buf, $o, $len))
      if ($len -ne $MiB -or $h -ne $zeroB64) { $chunks.Add([pscustomobject]@{ I = ($done + $o) / $MiB; Len = $len; H = $h }) }
    }
    $w = $r; if ($r % 512 -ne 0) { $w = $r + (512 - ($r % 512)); [Array]::Clear($buf, $r, $w - $r) }
    $dst.Write($buf, 0, $w)
    $done += $r
    if (($done - $last) -ge 1GB) { L ("Written {0} / {1} MB" -f [math]::Round($done/$MiB), [math]::Round($imgLen/$MiB)); $last = $done }
  }
  [void]$fullSha.TransformFinalBlock($buf, 0, 0)
  $src.Dispose()
  $srcHash = ($fullSha.Hash | ForEach-Object { $_.ToString('x2') }) -join ''
  if ($ExpectedHash -ne '' -and $srcHash -ne $ExpectedHash) { throw "The image file does not match its recorded SHA256 ($srcHash)" }
  L "Image written ($done bytes); source file SHA256 matches the recorded value: $($ExpectedHash -ne '')"
  L ("Non-empty 1 MiB chunks to verify: {0} of {1} ({2:N1} %)" -f $chunks.Count, [math]::Ceiling($imgLen / $MiB), (100.0 * $chunks.Count / [math]::Ceiling($imgLen / $MiB)))

  L 'Zeroing the rest of the card...'
  $zero = New-Object byte[] (4 * $MiB)
  [long]$pos = $done
  while ($pos -lt $diskSize) {
    $n2 = [int][math]::Min([long]$zero.Length, $diskSize - $pos)
    $dst.Write($zero, 0, $n2); $pos += $n2
  }
  $dst.Flush(); $dst.Dispose()
  L "Tail zeroed: $($diskSize - $done) bytes"

  if ($InjectCorruption) {
    $victim = $chunks[[int]($chunks.Count / 2)]
    $fc = [IO.File]::Open($devPath, 'Open', 'ReadWrite'); $fc.Seek(([long]$victim.I) * $MiB + 777, 'Begin') | Out-Null
    $b = $fc.ReadByte(); $fc.Seek(-1, 'Current') | Out-Null; $fc.WriteByte([byte]($b -bxor 0xFF)); $fc.Dispose()
    L "TEST: flipped one byte inside chunk $($victim.I)"
  }

  # ---------------------------------------------------------------- quick verification: read back only the non-empty chunks + the tail
  L 'Quick verify: reading back the non-empty chunks...'
  if ($TargetPath -eq '') { $rd = New-Object IO.FileStream($devPath, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite, 1MB) }
  else { $rd = [IO.File]::Open($devPath, 'Open', 'Read') }
  $bad = New-Object System.Collections.Generic.List[long]
  $vb = New-Object byte[] $MiB
  $count = 0; [long]$bytes = 0
  foreach ($c in $chunks) {
    $off = [long]$c.I * $MiB
    [void]$rd.Seek($off, [IO.SeekOrigin]::Begin)
    $want = [int]$c.Len; $got = 0
    while ($got -lt $want) { $k = $rd.Read($vb, $got, $want - $got); if ($k -le 0) { break }; $got += $k }
    $hh = [Convert]::ToBase64String($chunkSha.ComputeHash($vb, 0, $want))
    if ($got -ne $want -or $hh -ne $c.H) { $bad.Add([long]$c.I) }
    $count++; $bytes += $want
    if ($count % 1000 -eq 0) { L ("Verified {0} / {1} chunks ({2} MB)" -f $count, $chunks.Count, [math]::Round($bytes / $MiB)) }
  }
  $tailOk = $true
  [void]$rd.Seek($done, [IO.SeekOrigin]::Begin)
  [long]$tleft = $diskSize - $done
  while ($tleft -gt 0) {
    $want = [int][math]::Min([long]$MiB, $tleft)
    $got = 0
    while ($got -lt $want) { $k = $rd.Read($vb, $got, $want - $got); if ($k -le 0) { break }; $got += $k }
    # all-zero check by hash (fast): compare with the hash of the same number of zero bytes
    $zexp = if ($got -eq $MiB) { $zeroB64 } else { [Convert]::ToBase64String($chunkSha.ComputeHash((New-Object byte[] $got))) }
    if ($got -ne $want -or [Convert]::ToBase64String($chunkSha.ComputeHash($vb, 0, $got)) -ne $zexp) { $tailOk = $false; break }
    $tleft -= $want
  }
  $rd.Dispose()
  L ("Chunks verified: {0} ({1:N0} MB), differing: {2}; tail all zeros: {3}" -f $count, ($bytes / $MiB), $bad.Count, $tailOk)
  if ($bad.Count -gt 0) { L ("First differing chunks: " + (($bad | Select-Object -First 5) -join ', ')) }
  if ($bad.Count -eq 0 -and $tailOk) { L 'CARD OK (quick verify: all data chunks identical, tail wiped)' } else { L 'CARD MISMATCH' }
} catch {
  L "ERROR: $($_.Exception.Message)"
}
L 'END'
