# Create CHR VirtualBox VMs for GNS3, each with its own disk UUID and MAC addresses.
# Every CHR image from MikroTik has the same disk UUID, and VirtualBox refuses two disks with one UUID.
# So each disk is a plain file copy that gets a new UUID ("sethduuid"), and "createvm" gives new MACs.
# A disk that is already in the disk folder (<name>.vdi, not yet used by VirtualBox) is reused as is,
# after it gets a new UUID. No manual UUID step is needed.
#
# Usage (PowerShell):
#   .\New-ChrVms.ps1 -Project MTCRE-HomeLab -Names CHR-R1,CHR-R2,CHR-R3
#   .\New-ChrVms.ps1 -Project Lab-Baru -Names CHR-EDGE,CHR-CORE
# Disks go to E:\Networking\CHR\<Project>, VMs to E:\Networking\CHR\VirtualBox VMs\<Project>.
# Do not move them afterwards: VirtualBox keeps the full paths.

param(
    [Parameter(Mandatory)] [string[]] $Names,
    [Parameter(Mandatory)] [string]   $Project,                          # folder name, e.g. MTCRE-HomeLab
    [string] $SourceVdi   = "E:\Networking\CHR\chr-7.23.8.vdi",          # clean CHR image, never a configured one
    [string] $DiskFolder  = "E:\Networking\CHR\$Project",
    [string] $VmFolder    = "E:\Networking\CHR\VirtualBox VMs\$Project",
    [string] $HostOnly    = "VirtualBox Host-Only Ethernet Adapter",
    [int]    $MemoryMB    = 256,
    [int]    $NicCount    = 6                                             # ether1 = management, ether2..6 for GNS3 links
)

$ErrorActionPreference = "Stop"
$vbox = "C:\Program Files\Oracle\VirtualBox\VBoxManage.exe"

if (-not (Test-Path $SourceVdi)) {
    throw "Source disk not found: $SourceVdi (extract chr-7.23.8.vdi.zip first)"
}
New-Item -ItemType Directory -Force $DiskFolder, $VmFolder | Out-Null
$existing = & $vbox list vms

foreach ($name in $Names) {
    if ($existing -match "^`"$([regex]::Escape($name))`" ") {
        Write-Warning "$name already exists in VirtualBox, skipped"
        continue
    }
    $disk = Join-Path $DiskFolder "$name.vdi"
    if ((& $vbox list hdds) -match "^Location:\s+$([regex]::Escape($disk))$") {
        throw "Disk $disk is already used by VirtualBox; pick another name"
    }
    if (Test-Path $disk) {
        Write-Host "$name : reusing existing disk $disk"
    } else {
        Copy-Item $SourceVdi $disk
    }
    # New UUID, so it never clashes with another disk made from the same image
    & $vbox internalcommands sethduuid $disk | Out-Null
    if ($LASTEXITCODE) { throw "sethduuid failed for $name" }

    # New VM: VirtualBox generates new MAC addresses
    & $vbox createvm --name $name --ostype Linux_64 --basefolder $VmFolder --register | Out-Null
    if ($LASTEXITCODE) { throw "createvm failed for $name" }

    & $vbox modifyvm $name --memory $MemoryMB --cpus 1 --boot1 disk --audio-enabled off `
        --nic1 hostonly --hostonlyadapter1 $HostOnly --nictype1 virtio | Out-Null
    for ($i = 2; $i -le $NicCount; $i++) {
        # GNS3 rewires these to its own links when the node starts
        & $vbox modifyvm $name "--nic$i" null "--nictype$i" virtio | Out-Null
    }
    & $vbox storagectl $name --name SATA --add sata --controller IntelAhci --portcount 1 | Out-Null
    & $vbox storageattach $name --storagectl SATA --port 0 --device 0 --type hdd --medium $disk | Out-Null
    if ($LASTEXITCODE) { throw "storageattach failed for $name" }

    $uuid = (& $vbox showmediuminfo disk $disk | Select-String '^UUID:').ToString().Split()[-1]
    Write-Host "$name created, disk UUID $uuid"
}

# Self-check: every disk UUID must be unique
$uuids = & $vbox list hdds | Select-String '^UUID:' | ForEach-Object { $_.ToString().Split()[-1] }
$dupes = $uuids | Group-Object | Where-Object Count -gt 1
if ($dupes) { throw "Duplicate disk UUIDs found: $($dupes.Name -join ', ')" }
Write-Host "All disk UUIDs are unique."
