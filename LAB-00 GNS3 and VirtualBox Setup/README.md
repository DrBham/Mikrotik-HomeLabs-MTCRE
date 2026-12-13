# LAB-00 — GNS3 and VirtualBox Setup

**How the virtual MikroTik routers for every lab are built: one VirtualBox VM per router, a GNS3 template, and a management port reachable from WinBox.**

**Status:** Completed · **Platform:** Oracle VirtualBox, GNS3 2.2.61 with the GNS3 VM, MikroTik CHR RouterOS 7.23.8, WinBox 4 · **Evidence:** recorded (2026-12-11, Triangle zone of LAB-01 to LAB-03); management screenshots in step 7 recorded on 2026-12-08 with the same commands

![GNS3 VirtualBox VM templates CHR-R1 to CHR-R3: 256 MB, headless, no linked base, 6 adapters named ether{port1}](<GNS3 - VirtualBox VM Templates.png>)

## 📝 Plain summary

Every lab in this repository runs on virtual MikroTik routers (CHR) inside GNS3. This page shows how one router is made, once, so the lab pages can start directly with the topology. Each router is a full VirtualBox virtual machine with its own disk. Its first network port (`ether1`) sits on a private network between the laptop and the VMs, so WinBox can reach every router without a GNS3 cable. All other ports are left to GNS3 for the lab cables.

| Step | What is done | Result |
|---|---|---|
| 1 | Check the VirtualBox host-only network | Laptop is `192.168.56.1`, new routers get a DHCP address |
| 2 | Create the router VMs with one script | `CHR-R1`, `CHR-R2`, `CHR-R3` in VirtualBox, each with its own disk |
| 3 | Check the VM settings | Adapter 1 host-only, disk on SATA |
| 4 | Add one GNS3 template per router | Templates without "linked base VM" |
| 5 | Run the VPCS clients on the GNS3 VM | No extra console windows on Windows |
| 6 | Place and cable the nodes | The lab topology |
| 7 | Give each router a name and a management address | WinBox shows `CHR-R1` to `CHR-R3` on `.101` to `.103` |
| 8 | Test that the project survives a restart | Project reopens without errors |

## 🗺️ Management network

| Item | Value |
|---|---|
| VirtualBox network | `VirtualBox Host-Only Ethernet Adapter`, `192.168.56.0/24` |
| Laptop (host) | `192.168.56.1` |
| VirtualBox DHCP range | `192.168.56.105` to `192.168.56.254` (first boot only) |
| Router management address | `192.168.56.10N`, where N is the router number (`CHR-R1` = `.101`) |
| Router port | `ether1` = VirtualBox Adapter 1; GNS3 cables start at `ether2` |

The management addresses sit below the DHCP range, so they never clash with a DHCP lease.

## 📚 Theory

### Why one full VM per router

GNS3 can make **linked clones** of one base VM. A linked clone stores only its changes and depends on a snapshot of the base VM. This was tried first and dropped: GNS3 unregisters linked clones when the project closes, VirtualBox then loses their disks, and the project fails to open with *A differencing image of snapshot ... could not be found*. A full VM per router owns its disk, so closing GNS3 changes nothing.

### Disk UUID and MAC address

VirtualBox gives every disk an ID (UUID). Every CHR image from MikroTik has the **same** UUID, so a second copy of the image is refused: *Cannot register the hard disk ... because a hard disk ... with UUID ... already exists*. The script gives each copy a new UUID with `VBoxManage internalcommands sethduuid`. New VMs also get new MAC addresses, so WinBox can tell the routers apart.

### What GNS3 does with the adapters

GNS3 leaves Adapter 1 as it is in VirtualBox, because **Allow GNS3 to use any configured VirtualBox adapter** is off. When a node starts, GNS3 attaches Adapters 2 to 6 to its own UDP tunnels; these are the lab cables. Name format `ether{port1}` numbers the GNS3 ports from 1, so the label on the canvas matches the RouterOS interface name.

## 🚀 Build steps

**You need:** Oracle VirtualBox, GNS3 2.2.61 with the GNS3 VM, the free CHR 7.23.8 VirtualBox disk image (`chr-7.23.8.vdi.zip` from mikrotik.com/download), WinBox 4, and the script [`New-ChrVms.ps1`](New-ChrVms.ps1) from this folder.

### 1. Check the host-only network

In VirtualBox open **File → Tools → Network Manager → Host-only Networks**. The adapter must be `192.168.56.1/24` with its DHCP server enabled.

| Adapter | DHCP server |
|---|---|
| ![VirtualBox host-only adapter configured manually as 192.168.56.1/255.255.255.0](<VirtualBox - Host-only Adapter.png>) | ![VirtualBox host-only DHCP server enabled, range 192.168.56.105 to .254](<VirtualBox - Host-only DHCP Server.png>) |

### 2. Create the router VMs

1. Extract `chr-7.23.8.vdi.zip` next to the script. Keep the `.vdi` clean: never attach it to a VM, because the script copies it for every new router.

   ![CHR folder with chr-7.23.8.vdi, the zip and New-ChrVms.ps1](<CHR - Image and Script.png>)

2. Run the script with a project name and the router names:

   ```powershell
   & "E:\Networking\CHR\New-ChrVms.ps1" -Project MTCRE-HomeLab -Names CHR-R1,CHR-R2,CHR-R3
   ```

   For each name the script copies the image to `<Project>\<name>.vdi`, gives it a new UUID, creates the VM (256 MB, 1 CPU, Adapter 1 host-only virtio, Adapters 2–6 not attached virtio), attaches the disk, and finally checks that no two disks share a UUID. A `.vdi` that already has the router's name in the disk folder is reused. Change the paths at the top of the script if your folders differ.

   ✅ The script ends with `All disk UUIDs are unique.` One disk per router appears in the project folder, and the VMs appear in VirtualBox:

   ![Three router disks CHR-R1, CHR-R2, CHR-R3 in the MTCRE-HomeLab disk folder](<CHR - Router Disks.png>)

   ![VirtualBox Manager with CHR-R1, CHR-R2, CHR-R3 in the group Home-Labs-MTCRE, powered off](<VirtualBox - Router VMs.png>)

> [!WARNING]
> Do not move the disk or VM folders after the VMs are created. VirtualBox stores full paths, and a moved VM fails with "file not found".

### 3. Check the VM settings

Open **CHR-R1 → Settings** in VirtualBox:

| Adapter 1: management | Adapter 2: a GNS3 cable (node running) | Storage |
|---|---|---|
| ![CHR-R1 Adapter 1 attached to the host-only adapter, virtio-net](<VirtualBox - Adapter 1 Host-only.png>) | ![CHR-R1 Adapter 2 attached by GNS3 to a UDPTunnel generic driver while the node runs](<VirtualBox - Adapter 2 GNS3 Link.png>) | ![CHR-R1 storage: CHR-R1.vdi on the SATA AHCI controller](<VirtualBox - Storage.png>) |

Adapter 2 shows **Not attached** while the node is stopped and **Generic Driver / UDPTunnel** while GNS3 runs it. Leave Adapters 2–6 to GNS3.

### 4. Add the GNS3 templates

In GNS3 open **Edit → Preferences → VirtualBox VMs → New**, choose **Run this VirtualBox VM on my local computer**, pick the VM, and finish. Then select the template, press **Edit**, and set the values below. Repeat for every router.

![New VirtualBox VM template: server type, run on my local computer](<GNS3 - Template Server Type.png>)

| Tab | Field | Value | Why |
|---|---|---|---|
| General | Default name format | `{name}-{0}` | GNS3 requires `{0}` or `{id}`; rename the node after placing it |
| General | Console type | `none` | Routers are managed with WinBox |
| General | RAM | `256 MB` | Enough for CHR |
| General | On close | Power off the VM | |
| General | Start VM in headless mode | on | No VirtualBox window per router |
| General | Use as a linked base VM | **off** | See [Why one full VM per router](#why-one-full-vm-per-router) |
| Network | Adapters | `6` | `ether1` management plus `ether2`–`ether6` for cables |
| Network | Name format | `ether{port1}` | Canvas labels match RouterOS names |
| Network | Type | Paravirtualized Network (virtio-net) | Same type as the script, lighter on the CPU |
| Network | Allow GNS3 to use any configured VirtualBox adapter | **off** | Keeps Adapter 1 on the host-only network |

| General | Network |
|---|---|
| ![GNS3 template CHR-R1 general settings: name format {name}-{0}, console none, 256 MB, power off, headless on, linked base off](<GNS3 - Template General.png>) | ![GNS3 template CHR-R1 network settings: 6 adapters, ether{port1}, virtio-net, use any adapter off](<GNS3 - Template Network.png>) |

✅ The template list shows one template per router, `Linked base VM: False` (image at the top of this page).

### 5. Run the VPCS clients on the GNS3 VM

When a VPCS node is dragged onto the canvas, choose the server **GNS3 VM**. VPCS on the local server opens a `vpcs.exe` console window on Windows for every PC; on the GNS3 VM it runs in the background and opens only when you double-click the node. GNS3 links the local CHR routers and the VPCS nodes on the GNS3 VM automatically.

![GNS3 server choice when adding a VPCS: GNS3 VM selected](<GNS3 - VPCS on GNS3 VM.png>)

> [!NOTE]
> Start the GNS3 VM before you open the project. Without it the VPCS nodes cannot start.

### 6. Place and cable the nodes

Drag each router template onto the canvas and rename it (right-click → **Change hostname**: `CHR-R1-1` → `CHR-R1`). Renaming is safe with full VMs: it changes only the canvas label. Cable the nodes as the lab page says, starting at `ether2`. The Triangle zone of [LAB-01](../LAB-01%20Static%20Routing%20and%20More%20Specific%20Routes/) is the first example.

### 7. Name the routers and set their management address

Press **Start all** and open WinBox → **Neighbors**. Each new router shows the default identity `CHR` and a DHCP address from the host-only network. Match a router to its VM by the MAC address of Adapter 1 (VirtualBox → Settings → Network), because the DHCP order changes with boot order.

![WinBox Neighbors before setup: three routers named CHR with DHCP addresses .126 to .128](<WinBox - Neighbors Before.png>)

Connect to each router (log in as `admin` with an empty password, then set a new password) and run:

```routeros
# CHR-R1 (use CHR-R2 / .102 and CHR-R3 / .103 on the other routers)
/system identity set name=CHR-R1
/ip address add address=192.168.56.101/24 interface=ether1
/ip dhcp-client remove [find interface=ether1]
```

The same steps in WinBox on CHR-R1: System → Identity, then IP → Addresses → New, then IP → DHCP Client → Remove.

| | |
|---|---|
| ![CHR-R1 identity set to CHR-R1](<R1 - Identity.png>) | ![CHR-R1 addresses before: only the DHCP address](<R1 - Address Before.png>) |
| ![CHR-R1 new address 192.168.56.101/24 on ether1](<R1 - Add Management Address.png>) | ![CHR-R1 addresses after: static .101 next to the DHCP address](<R1 - Address After.png>) |
| ![CHR-R1 DHCP client on ether1 being removed](<R1 - Remove DHCP Client.png>) | |

CHR-R2 and CHR-R3 get the same three steps:

| CHR-R2 | CHR-R3 |
|---|---|
| ![CHR-R2 identity](<R2 - Identity.png>) | ![CHR-R3 identity](<R3 - Identity.png>) |
| ![CHR-R2 addresses with static .102](<R2 - Address After.png>) | ![CHR-R3 addresses before: only the DHCP address](<R3 - Address Before.png>) |
| ![CHR-R2 DHCP client list empty after removal](<R2 - DHCP Client Removed.png>) | ![CHR-R3 new address 192.168.56.103/24 on ether1](<R3 - Add Management Address.png>) |
| | ![CHR-R3 DHCP client on ether1 being removed](<R3 - Remove DHCP Client.png>) |

Removing the DHCP client drops the WinBox session that used the DHCP address; reconnect to the `.10N` address.

✅ WinBox Neighbors lists CHR-R1, CHR-R2 and CHR-R3 on `.101` to `.103`, and the laptop pings all three:

![WinBox Neighbors after setup: CHR-R1 to CHR-R3 on 192.168.56.101 to .103](<WinBox - Neighbors After.png>)

### 8. Test that the project survives a restart

Press **Stop all**, close GNS3, start the GNS3 VM, and open the project again.

✅ The project opens without errors, and every router keeps its identity and management address. Checked on 2026-12-11 for CHR-R1 to CHR-R3.

Before each lab, save a restore point on every router of the zone, with the router name in the file name. Each lab page shows this step.

```routeros
/system backup save name=before-LAB-01-CHR-R1
/export file=before-LAB-01-CHR-R1
```

GNS3 snapshots are not used: the RouterOS backup stays inside the router and does not depend on GNS3.

## ⚡ Shortcut: open the ready-made GNS3 project

The folder [`GNS3/`](../GNS3/) holds the GNS3 projects, for example `GNS3/LAB-01-MTCRE/LAB-01-MTCRE.gns3`, with the nodes already placed, cabled and labelled. Labs with the same cabling share one project, and the folder name lists them: `GNS3/LAB-02-03-MTCRE/` is for LAB-02 and LAB-03. A new file is added each time a lab changes the topology. The files hold no router disks, so you only add the routers:

1. Do steps 1 and 2 with the router names the lab uses (LAB-01 to LAB-03: `CHR-R1`, `CHR-R2`, `CHR-R3`). GNS3 finds each router by its VirtualBox VM name, so the names must match exactly.
2. Start the GNS3 VM, then in GNS3 choose **File → Open project** and pick `GNS3/LAB-XX-MTCRE/LAB-XX-MTCRE.gns3` from your clone of this repository. Open one lab project at a time: labs share the same router VMs.
3. Do step 7 on every router: new VMs still have the default identity and a DHCP address.

The project files were saved with GNS3 2.2.63 and runs the VPCS nodes on the GNS3 VM (step 5).

## 🛠️ Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| `Cannot register the hard disk ... with UUID ... already exists` | A copy of the CHR image with the same UUID is already registered | Use the script; it gives each copy a new UUID. For a single file: `VBoxManage internalcommands sethduuid <file>.vdi` |
| `A differencing image of snapshot ... could not be found` when opening the project | Linked clones lost their disks | Use full VMs and templates with linked base off |
| `The default name format must contain at least {0} or {id}` | Name format `{name}` alone | Use `{name}-{0}` and rename the node |
| Router not in WinBox Neighbors | Adapter 1 not host-only, or "use any adapter" on | Check step 3 and the template Network tab |
| VPCS nodes fail to start | GNS3 VM not running | Start the GNS3 VM, then the nodes |
| A `vpcs.exe` window opens for every PC | VPCS runs on the local server | Recreate the PCs on the GNS3 VM (step 5) |

## ⚠️ Limitations

- QEMU CHR in the GNS3 VM is not used: Hyper-V with Memory Integrity is on in this Windows 11 laptop, so the GNS3 VM has no KVM acceleration.
- The free CHR licence limits every interface to about 1 Mbps. The labs test reachability and path choice, not speed.
- The script paths point to `E:\Networking\CHR`; edit them for another machine.

## 💡 Lessons learned

- Linked clones save disk space but break when GNS3 closes the project. Full VMs cost about 50 MB of disk per router and never break.
- Every CHR image shares one disk UUID. Give each copy a new one before VirtualBox sees it.
- Matching routers by MAC address is reliable; matching by DHCP order is not.

## 📖 Glossary

| Term | Meaning |
|---|---|
| **CHR** | Cloud Hosted Router: MikroTik RouterOS as a virtual machine. |
| **GNS3 / GNS3 VM** | Network simulator / a Linux VM that runs GNS3 nodes such as VPCS. |
| **Template** | A GNS3 entry that turns a VirtualBox VM into a node you can drag onto the canvas. |
| **Linked clone** | A VM copy that stores only its changes and depends on a base VM snapshot. |
| **Host-only network** | A private network between the laptop and its VMs, not connected to the internet. |
| **UUID** | A unique ID VirtualBox gives every disk. |
| **Headless** | A VM that runs without its own window. |
| **virtio-net** | A virtual network card designed for VMs, lighter than an emulated Intel card. |
| **VPCS** | A very small simulated PC for ping and traceroute. |

## 🗂️ Files

| File | Content |
|---|---|
| `../GNS3/LAB-XX-MTCRE/LAB-XX-MTCRE.gns3` | Ready-made GNS3 project per lab (shortcut section) |
| `New-ChrVms.ps1` | Creates CHR VMs with their own disk UUID and MAC addresses (step 2) |
| `VirtualBox - Host-only Adapter.png`, `VirtualBox - Host-only DHCP Server.png` | Host-only network (step 1) |
| `CHR - Image and Script.png`, `CHR - Router Disks.png`, `VirtualBox - Router VMs.png` | Image, disks and VMs (step 2) |
| `VirtualBox - Adapter 1 Host-only.png`, `VirtualBox - Adapter 2 GNS3 Link.png`, `VirtualBox - Storage.png` | VM settings (step 3) |
| `GNS3 - Template Server Type.png`, `GNS3 - Template General.png`, `GNS3 - Template Network.png`, `GNS3 - VirtualBox VM Templates.png` | GNS3 templates (step 4) |
| `GNS3 - VPCS on GNS3 VM.png` | VPCS server choice (step 5) |
| `WinBox - Neighbors Before.png`, `WinBox - Neighbors After.png`, `R1 - …`, `R2 - …`, `R3 - …` | Management setup (step 7) |

## ⬅️ Back to index

[All labs](../README.md) · Next: [LAB-01 — Static Routing and More Specific Routes](../LAB-01%20Static%20Routing%20and%20More%20Specific%20Routes/)
