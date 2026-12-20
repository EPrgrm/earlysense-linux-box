$z = "C:\Program Files\7-Zip\7z.exe"
$g = "C:\path\to\project\golden"
$img = "$g\antix-box-golden-2026-12-15-clean.img"
$tmp = "$env:TEMP\earlysense-work\golden-fs"
New-Item -ItemType Directory -Force $tmp | Out-Null
"$(Get-Date -f HH:mm:ss) extracting the ext4 partition from the image (read-only source)..."
& $z e -t# $img "2.ext" "-o$tmp" -y 2>&1 | Select-String 'Everything is Ok|ERROR|Error'
$fs = "$tmp\2.ext"
"$(Get-Date -f HH:mm:ss) listing..."
$lst = "$tmp\list.txt"
& $z l -tExt $fs -slt > $lst 2>&1
$paths = Select-String -Path $lst -Pattern '^Path = ' | ForEach-Object { $_.Line.Substring(7) }
"files+dirs: $($paths.Count)"
function Has($p) { $n = $p.Replace('/','\'); [bool]($paths | Where-Object { $_ -eq $n }) }
"--- must exist"
foreach ($p in 'usr/local/bin/boxdemo','usr/local/bin/touch-calibrate','usr/local/sbin/ioboard','usr/local/sbin/ioboard-init','usr/local/sbin/enable-ssh','usr/local/sbin/disable-ssh','usr/local/sbin/touch-save-calibration','etc/init.d/ioboard-init','etc/init.d/firstboot-ids','etc/init.d/zramswap','etc/X11/xorg.conf.d/99-calibration.conf','etc/sudoers.d/ioboard','etc/sudoers.d/touch-calibrate','etc/slimski.local.conf','home/user/Desktop/Start Here/README-FIRST.md','home/user/Desktop/boxdemo.desktop','home/user/Desktop/touch-calibrate.desktop','home/user/.icewm/toolbar','home/user/.desktop-session/startup') {
  "{0,-6} {1}" -f $(if (Has $p) {'OK'} else {'MISSING'}), $p
}
"--- must NOT exist"
foreach ($p in 'home/user/.ssh/authorized_keys','home/user/.ssh/known_hosts','etc/ssh/ssh_host_ed25519_key','etc/ssh/ssh_host_rsa_key','etc/ssh/ssh_host_ecdsa_key','etc/runit/runsvdir/default/ssh','var/lib/connman/wifi_<adapter-mac>_<ssid-hex>_managed_psk','etc/X11/xorg.conf.d/99-calibration.conf.libinput-bak','home/user/.config/box-touch-calibrated') {
  "{0,-6} {1}" -f $(if (Has $p) {'PRESENT!'} else {'absent'}), $p
}
"--- extract a few files and compare"
& $z x -tExt $fs "-o$tmp\x" -y "usr\local\bin\boxdemo" "usr\local\bin\touch-calibrate" "etc\X11\xorg.conf.d\99-calibration.conf" "home\user\.bash_history" "etc\machine-id" "var\lib\connman\settings" 2>&1 | Select-String 'Everything is Ok|Error'
$src = "C:\path\to\project\box-files"
foreach ($pair in @(@('usr\local\bin\boxdemo','boxdemo.py'), @('usr\local\bin\touch-calibrate','touch-calibrate'))) {
  $a = (Get-FileHash "$tmp\x\$($pair[0])" -Algorithm SHA256).Hash
  $c = (Get-Content "$src\$($pair[1])" -Raw) -replace "`r`n","`n"
  $bytes = [Text.Encoding]::UTF8.GetBytes($c)
  $bh = ([BitConverter]::ToString([Security.Cryptography.SHA256]::Create().ComputeHash($bytes)) -replace '-','')
  "{0}: image {1} vs local source {2} -> {3}" -f $pair[1], $a.Substring(0,12), $bh.Substring(0,12), $(if ($a -eq $bh) {'IDENTICAL'} else {'DIFFERENT'})
}
"calibration conf in image:"; Get-Content "$tmp\x\etc\X11\xorg.conf.d\99-calibration.conf" | Select-String 'Driver|Calibration"'
"bash_history size: $((Get-Item "$tmp\x\home\user\.bash_history").Length) bytes; machine-id size: $((Get-Item "$tmp\x\etc\machine-id").Length) bytes"
"connman settings:"; Get-Content "$tmp\x\var\lib\connman\settings" | Select-String -NotMatch 'Passphrase' | Select-Object -First 8
Remove-Item $fs -Force
"$(Get-Date -f HH:mm:ss) temporary partition file deleted"
