# LAB-11 — VLAN and Switch Chip on hAP lite

**The same two VLANs built twice on a real hAP lite: once in the bridge (CPU does the work) and once in the switch chip (hardware does the work).**

**Status:** Planned · **Platform:** MikroTik hAP lite RB941-2nD (switch chip Atheros8227), RouterOS 7.25.2, Windows laptop, WinBox · **Evidence:** traced (commands written from the RouterOS 7 manual, not run yet)
**Skills:** MTCRE Module 3: VLAN and switch chip configuration on RouterBOARDs, hardware offload, bridge VLAN filtering on a RouterBOARD, DHCP per VLAN

<!-- Add Topology.png (drawn diagram or photo) after the lab run -->

## 📝 Plain summary

A small MikroTik router has a **switch chip**: hardware that moves frames between its Ethernet ports without bothering the processor. VLANs can be set up in two places: in the software bridge, which works on every model but makes the processor handle every frame, or in the switch chip itself, which keeps the work in hardware. This lab builds the same two networks both ways on a hAP lite and compares them.

| Part | What is done | Expected result |
|---|---|---|
| 0 | Backup, read the switch chip type | `/interface ethernet switch print` shows `Atheros8227` |
| A | VLAN 10 on `ether3`, VLAN 20 on `ether4` with bridge VLAN filtering | Laptop gets `192.168.110.x` on `ether3`, `192.168.120.x` on `ether4`; port flag `H` disappears |
| B | Same VLANs in the switch chip VLAN table, bridge filtering off | Same addresses; flag `H` stays on the ports |
| C | Compare CPU load while pinging | Part B uses less CPU for traffic between switch ports (to be measured) |

## 🗺️ Topology

```text
  Home router / Internet
          |
        ether1 (WAN, DHCP client, outside the bridge)
   +-----------------------------------------------+
   |  hAP lite  bridge: ether2, ether3, ether4, wlan1  |
   |  VLAN 1 (untagged): 192.168.88.1/24 (default)  |
   |  vlan10: 192.168.110.1/24   vlan20: 192.168.120.1/24
   +-----------------------------------------------+
     ether2         ether3          ether4         wlan1
   (unused)      access VLAN 10   access VLAN 20   management Wi-Fi
                    |                |               |
               laptop cable    (move cable here)   phone or laptop Wi-Fi
```

### Addressing

| Item | Value | Purpose |
|---|---|---|
| `bridge` | `192.168.88.1/24` (default config) | Management over Wi-Fi and `ether2` |
| `vlan10` | `192.168.110.1/24`, DHCP pool `.100–.199` | VLAN 10 on `ether3` |
| `vlan20` | `192.168.120.1/24`, DHCP pool `.100–.199` | VLAN 20 on `ether4` |
| `ether1` | DHCP client from the home router | Internet |

## 📚 Theory

### Switch chip and the CPU

Ports on the same switch chip can exchange frames in hardware. In RouterOS this is **hardware offload**, shown as flag `H` on `/interface bridge port print`. Without it, every frame between two ports goes through the CPU, which on a hAP lite (650 MHz, one core) quickly becomes the bottleneck.

### Which method is offloaded on the hAP lite

According to the RouterOS manual (Switch Chip Features), the hAP lite's **Atheros8227** has a VLAN table with 4096 entries. Bridge VLAN filtering is hardware-offloaded only on specific chips (MT7621, MT7531, EN7523, RTL8367, some Marvell); Atheros8227 is not one of them. So:

| Method | Where VLANs are handled | Offload on hAP lite |
|---|---|---|
| Bridge VLAN filtering (part A) | Software bridge | No: flag `H` disappears |
| Switch chip VLAN table (part B) | Atheros8227 hardware | Yes: flag `H` stays |

### Switch chip VLAN settings

| Setting | Values used | Meaning |
|---|---|---|
| `/interface ethernet switch vlan` | `vlan-id`, `ports` | Which ports belong to each VLAN |
| `vlan-mode` | `secure` | Only VLANs listed in the table may enter, and only on member ports |
| `vlan-mode` | `fallback` | Frames with a VLAN not in the table pass as if there were no VLANs |
| `vlan-header` | `always-strip` | Remove the tag when leaving (access port) |
| `vlan-header` | `leave-as-is` | Keep tags as they are (CPU port) |
| `default-vlan-id` | `10`, `20` | VLAN given to untagged frames entering (like a PVID) |
| `switch1-cpu` | | The internal port between switch chip and CPU; acts as a trunk |

### Why the CPU port uses `fallback` here

`ether1` (WAN) and `ether2` are on the same switch chip and send untagged frames to the CPU. With `secure` on `switch1-cpu`, frames whose VLAN is not in the table could be dropped, cutting the Internet uplink. `fallback` keeps them working while VLAN 10 and 20 follow the table. This choice is `traced`; record what really happens.

### Firewall in the default configuration

The default config drops input from interfaces not in the interface list `LAN`. New VLAN interfaces are not in it, so DHCP on them would be blocked until `vlan10` and `vlan20` are added to `LAN`.

## 🚀 Rebuild and verify

> Steps and expected results are `traced`: written from the RouterOS 7 manual, not yet run on the hAP lite.

> [!WARNING]
> Switch and bridge VLAN changes can cut your access to the router. Take a backup first, manage the router over **Wi-Fi** during this lab, and use Safe Mode (`Ctrl+X` in the terminal). If you lose access, hold the reset button to return to the default config.

**You need:** the hAP lite with its default configuration, a laptop with a cable and Wi-Fi, WinBox.

1. Section 0: backup and switch type.
   ✅ `/interface ethernet switch print` shows `switch1` type `Atheros8227`. `/interface bridge port print` shows `H` on `ether2`–`ether4`.
2. Section 1 (bridge VLAN filtering) and section 2 (addresses, DHCP, LAN list).
   ✅ Cable on `ether3`: laptop `ipconfig` shows `192.168.110.x`. Cable on `ether4`: `192.168.120.x`. Port flags `H` gone.
3. From the laptop on `ether3`, `ping 192.168.88.1` and the Wi-Fi phone's address.
   ✅ Replies: the router routes between VLANs.
4. Section 3: turn bridge filtering off and build the switch chip VLAN table.
   ✅ Same DHCP results on `ether3` and `ether4`. Flag `H` back on the ports. `/interface ethernet switch vlan print` shows both VLANs.
5. Section 4: CPU load comparison.
   ✅ Record `/system resource monitor` during a long ping or file copy in both modes.

**Reset:** `/system backup load name=LAB-11-start` or `/system reset-configuration` to return to the default config.

## 🔧 Configuration

### 0. Backup and inspection

```routeros
/system backup save name=LAB-11-start
/export file=LAB-11-start
/interface ethernet switch print
/interface ethernet switch port print
/interface bridge port print
```

### 1. Part A: bridge VLAN filtering

```routeros
/interface bridge port set [find interface=ether3] pvid=10
/interface bridge port set [find interface=ether4] pvid=20
/interface bridge vlan add bridge=bridge vlan-ids=10 tagged=bridge untagged=ether3
/interface bridge vlan add bridge=bridge vlan-ids=20 tagged=bridge untagged=ether4
/interface vlan add name=vlan10 interface=bridge vlan-id=10
/interface vlan add name=vlan20 interface=bridge vlan-id=20
/interface bridge set bridge vlan-filtering=yes

/interface bridge vlan print
/interface bridge port print
```

`tagged=bridge` makes the router itself a member of each VLAN so `vlan10` and `vlan20` receive traffic. VLAN 1 stays untagged on `ether2` and `wlan1` (their default PVID), so management keeps working.

### 2. Addresses, DHCP and the LAN list

```routeros
/ip address add address=192.168.110.1/24 interface=vlan10
/ip address add address=192.168.120.1/24 interface=vlan20
/ip pool add name=pool-vlan10 ranges=192.168.110.100-192.168.110.199
/ip pool add name=pool-vlan20 ranges=192.168.120.100-192.168.120.199
/ip dhcp-server add name=dhcp-vlan10 interface=vlan10 address-pool=pool-vlan10
/ip dhcp-server add name=dhcp-vlan20 interface=vlan20 address-pool=pool-vlan20
/ip dhcp-server network add address=192.168.110.0/24 gateway=192.168.110.1 dns-server=192.168.110.1
/ip dhcp-server network add address=192.168.120.0/24 gateway=192.168.120.1 dns-server=192.168.120.1
/interface list member add list=LAN interface=vlan10
/interface list member add list=LAN interface=vlan20
```

```powershell
ipconfig /renew
ipconfig
```

### 3. Part B: switch chip VLAN table

```routeros
# Undo the bridge VLAN filtering
/interface bridge set bridge vlan-filtering=no
/interface bridge vlan remove [find vlan-ids=10]
/interface bridge vlan remove [find vlan-ids=20]
/interface bridge port set [find interface=ether3] pvid=1
/interface bridge port set [find interface=ether4] pvid=1

# Switch chip
/interface ethernet switch vlan add switch=switch1 vlan-id=10 ports=ether3,switch1-cpu
/interface ethernet switch vlan add switch=switch1 vlan-id=20 ports=ether4,switch1-cpu
/interface ethernet switch port set ether3 vlan-mode=secure vlan-header=always-strip default-vlan-id=10
/interface ethernet switch port set ether4 vlan-mode=secure vlan-header=always-strip default-vlan-id=20
/interface ethernet switch port set switch1-cpu vlan-mode=fallback vlan-header=leave-as-is

# Check
/interface ethernet switch vlan print
/interface ethernet switch port print
/interface bridge port print
```

`vlan10` and `vlan20` stay on `bridge`: frames from `ether3` reach the CPU tagged with VLAN 10 through `switch1-cpu`, and the bridge hands them to `vlan10`.

### 4. CPU comparison

```routeros
/system resource monitor
/tool profile duration=10
```

Run a continuous ping or a file copy between the laptop on `ether3` and a device on `ether2`/Wi-Fi in each mode, and record the CPU figure.

## 📊 Results

To be filled after the lab run.

| Test | Expected | Recorded |
|---|---|---|
| Switch type | `Atheros8227` | pending |
| Part A: laptop on `ether3` / `ether4` | `192.168.110.x` / `192.168.120.x` | pending |
| Part A: flag `H` on ports | Gone | pending |
| Part B: same DHCP results | Yes | pending |
| Part B: flag `H` on ports | Present | pending |
| Internet via `ether1` during part B | Still works (`fallback` on CPU port) | pending |
| CPU load, part A vs part B | To be measured | pending |

## 🛠️ Troubleshooting

| Symptom | Likely cause | Check / fix |
|---|---|---|
| No DHCP address on `ether3` | `vlan10` not in interface list `LAN`, so the firewall drops DHCP | Section 2 list members |
| Lost WinBox after enabling filtering | Management port PVID changed | Use Wi-Fi; Safe Mode rolls back |
| Part B: `ether3` gets an address from VLAN 1 | Bridge filtering still on, or switch port not `secure` | `/interface ethernet switch port print` |
| Internet lost in part B | CPU port `secure` drops untagged WAN frames | Set `switch1-cpu vlan-mode=fallback` |
| `switch vlan` menu missing | Wrong RouterOS menu path for this build | `/interface ethernet switch print`; record the actual menu |

## ⚠️ Limitations

- One hAP lite only: no trunk to a second switch. The CPU port plays the trunk role.
- The laptop cannot easily send tagged frames on Windows, so only access ports are tested from outside.
- CPU figures from a home lab are indicative, not a benchmark.

## 💡 Lessons learned

To be written after the lab run.

## 📖 Glossary

| Term | Meaning |
|---|---|
| **Switch chip** | Hardware inside the router that switches frames between Ethernet ports. |
| **Hardware offload (`H`)** | Frames switched by the chip without the CPU. |
| **CPU port (`switch1-cpu`)** | The internal link between switch chip and processor. |
| **VLAN table** | The switch chip's list of VLANs and their member ports. |
| **`secure` / `fallback`** | Strict VLAN checking / let unknown VLANs pass. |
| **Access port** | A port in one VLAN, frames untagged. |
| **PVID / default-vlan-id** | VLAN given to untagged frames entering a port. |
| **Bridge VLAN filtering** | VLAN handling in the software bridge. |
| **Interface list `LAN`** | Default-config group of interfaces the firewall trusts. |
| **Safe Mode** | Rolls back changes if the management session drops. |
| **DHCP** | Automatic address assignment. |

## 🗂️ Files

| File | Content |
|---|---|
| `Topology.png` | Lab diagram or photo (after the run) |
| `LAB-11-hAP-lite.rsc` | Export, serial and MAC addresses removed (after the run) |

## ⬅️ Back to index

[All labs](../README.md) · Previous: [LAB-10](../LAB-10%20VLAN%2C%20Managed%20Switch%20and%20QinQ/) · Next: [LAB-12 — OSPF Single Area](../LAB-12%20OSPF%20Single%20Area/)
