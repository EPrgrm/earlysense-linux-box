$ErrorActionPreference = 'Stop'
$log = '$env:TEMP\earlysense-work\vbox-setup.log'
function L($m) { $t = "$(Get-Date -Format HH:mm:ss) $m"; Add-Content -Path $log -Value $t; Write-Host $t }
function VB {
  $ErrorActionPreference = 'Continue'
  $o = (& $script:vbm @args 2>&1 | Out-String).Trim()
  $code = $LASTEXITCODE
  if ($o) { L "  vbm: $o" }
  if ($code -ne 0) { throw "VBoxManage failed ($code): $args" }
}
Set-Content -Path $log -Value ''
try {
  $script:vbm = 'C:\Program Files\Oracle\VirtualBox\VBoxManage.exe'
  $n = 2
  $iso = 'C:\path\to\project\iso\antiX-23.2_x64-full.iso'
  $vmdir = 'C:\path\to\project\vm'
  $vmdk = Join-Path $vmdir 'cf-raw.vmdk'
  $name = 'earlysense-cf'
  $d = Get-Disk -Number $n
  if ($d.BusType -ne 'USB' -or $d.IsSystem -or $d.IsBoot -or $d.FriendlyName -notlike 'FNK TECH*' -or $d.Size -ne 16391340032) { throw "Safety check failed ($($d.FriendlyName), $($d.BusType), $($d.Size))" }
  L "CF disk OK: disk $n $($d.FriendlyName)"
  New-Item -ItemType Directory -Force $vmdir | Out-Null
  Get-Partition -DiskNumber $n | Where-Object DriveLetter | ForEach-Object {
    Remove-PartitionAccessPath -DiskNumber $n -PartitionNumber $_.PartitionNumber -AccessPath ("{0}:\" -f $_.DriveLetter)
    L "Drive letter $($_.DriveLetter): detached"
  }
  if (-not (Test-Path $vmdk)) { VB internalcommands createrawvmdk -filename $vmdk -rawdisk "\\.\PhysicalDrive$n" } else { L 'raw vmdk already exists, reusing' }
  VB createvm --name $name --ostype Debian_64 --register --basefolder $vmdir
  VB modifyvm $name --memory 1024 --cpus 1 --vram 16 --firmware bios --boot1 dvd --boot2 disk --boot3 none --boot4 none --audio-driver none --nic1 nat
  VB storagectl $name --name IDE --add ide --controller PIIX4
  VB storageattach $name --storagectl IDE --port 0 --device 0 --type hdd --medium $vmdk
  VB storageattach $name --storagectl IDE --port 1 --device 0 --type dvddrive --medium $iso
  L 'VM configured, starting'
  VB startvm $name --type gui
  L 'VM STARTED'
} catch {
  L "ERROR: $($_.Exception.Message)"
}
L 'END'
