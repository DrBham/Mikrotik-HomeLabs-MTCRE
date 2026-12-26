# LAB-11 — VLAN and Switch Chip on hAP lite

**The same two VLANs built twice on a real hAP lite: first in the bridge, where the processor does the work, then in the switch chip, where the hardware does it. A CPU measurement shows the difference.**

**Status:** Completed · **Platform:** MikroTik hAP lite RB941-2nD (switch chip Atheros 8227), RouterOS 7.25.2, Windows 11 laptop, WinBox 4 · **Evidence:** recorded (2026-12-26): every part below was run and captured
**Skills:** MTCRE Module 3: VLAN and switch chip configuration on RouterBOARDs, hardware offload, bridge VLAN filtering on a RouterBOARD, router setup from an empty configuration

## 📝 Plain summary

A **VLAN** splits one physical switch into several separate networks. A small MikroTik router can make that split in two places. The **bridge** is a switch made in software, so the processor (CPU) handles every frame, the unit of data on a network cable. The **switch chip** is a separate piece of hardware that moves frames between the ports by itself. This lab builds the same two networks both ways on one router and measures what each costs.

| Part | What is done | Recorded result |
|---|---|---|
| Setup | Empty hAP lite: Wi-Fi for management, Internet, firewall | Laptop manages the router over Wi-Fi; `ether1` gets an address |
| A, bridge | VLAN 10 on `ether3`, VLAN 20 on `ether4`, bridge VLAN filtering on | Both VLANs work; the hardware flag `H` disappears |
| B, switch chip | The same VLANs in the switch chip, bridge VLAN filtering off | Same addresses, same ping results; flag `H` is back |
| C, comparison | A download between two ports of one VLAN, both ways, about 37 Mbps | Switch chip: CPU stays at 2.5%. Bridge: CPU goes from 3.5% to 8.5% |

## 🗺️ Topology

This lab runs on hardware, so there is no GNS3 project. One laptop plays every client: its Wi-Fi manages the router, and its cable moves between `ether3` and `ether4`.

![LAB-11 topology. Parts A and B: home router on ether1, laptop cable on ether3 in VLAN 10 or ether4 in VLAN 20, laptop Wi-Fi on wlan1 for management. Part C: home router on ether2 and laptop on ether3, both in VLAN 30](Topology.png)

### Addressing

| Interface | Address | Role |
|---|---|---|
| `ether1` | DHCP client, `192.168.1.15/24` in this run | WAN: the cable to the home router |
| `wlan1` | `192.168.88.1/24`, DHCP server | Management Wi-Fi `MTCRE-LAB`, not in the bridge |
| `vlan10` on `bridge1` | `192.168.110.1/24`, DHCP pool `.100–.199` | VLAN 10, laptop on `ether3` |
| `vlan20` on `bridge1` | `192.168.120.1/24`, DHCP pool `.100–.199` | VLAN 20, laptop on `ether4` |
| `ether2` | None | Member of `bridge1`, used only in part C |

`192.168.1.0/24` is the home network. If yours also uses `192.168.88.0/24`, choose another range for `wlan1`.

## 📚 Theory

The ideas each step needs are explained inside that step in [Rebuild and verify](#-rebuild-and-verify). This section holds the overview and the reference tables.

### Two paths for a frame

`ether1` to `ether4` all sit on the switch chip. One internal port, **`switch1 cpu`**, connects the chip to the processor.

| Path | Used by |
|---|---|
| Port → switch chip → port | Two ports of the same bridge, when the bridge is **hardware offloaded** |
| Port → switch chip → `switch1 cpu` → CPU → back | Everything RouterOS must handle: routing, NAT, firewall, Wi-Fi, and bridging without offload |

**Hardware offload** means the bridge hands its work to the switch chip. RouterOS shows it as flag `H` in Bridge → Ports. According to the MikroTik manual, the Atheros 8227 can offload a plain bridge but not **bridge VLAN filtering**. It does have its own VLAN table, with up to 4K (4096) entries.

| Method | Who separates the VLANs | Flag `H` on the hAP lite |
|---|---|---|
| Bridge VLAN filtering (part A) | CPU | Gone |
| Switch chip VLAN table (part B) | Atheros 8227 | Present |

Traffic **between** two VLANs is routed, so it uses the CPU with either method. Only traffic inside one VLAN, between two ports, can stay in the chip. That is why part C measures exactly that.

### The same idea, two sets of names

| Question | Bridge (part A) | Switch chip (part B) |
|---|---|---|
| Which VLAN does an untagged frame join? | **PVID** (port VLAN ID) | **Default VLAN ID** |
| Which ports carry this VLAN? | Bridge → VLANs | Switch → VLAN |
| Does the frame leave with a tag? | Tagged or Untagged in the VLAN table | **VLAN Header** of the port |
| Is membership enforced? | VLAN Filtering and Ingress Filtering | **VLAN Mode** of the port |
| How does the VLAN reach RouterOS? | `bridge1` is a tagged member | `switch1 cpu` is a member |

A **tag** is a small label in the frame that holds the VLAN number.

### Switch port settings

| Setting | Value | Meaning |
|---|---|---|
| VLAN Mode | `disabled` | The port ignores the VLAN table (default) |
| | `fallback` | Known VLANs follow the table; a VLAN that is not in the table still passes |
| | `check` | The VLAN must be in the table, and the port a frame leaves by must be a member |
| | `secure` | As `check`, and the port a frame arrives on must be a member too. Used here |
| VLAN Header | `leave as is` | Tags are not changed (default). Used on `switch1 cpu` |
| | `always strip` | The tag is removed on the way out: an **access port** for a PC |
| | `add if missing` | A tag is added on the way out: a **trunk port** that carries several VLANs |
| Default VLAN ID | `10`, `20`, `30` | The VLAN for frames that arrive without a tag |
| | `0` | No VLAN given. The manual says that on this chip only `0` works for untagged access to the CPU |

### Flags and symbols in the screenshots

| Text | Where | Meaning |
|---|---|---|
| `H` | Bridge → Ports | Hardware offloaded: the switch chip does the bridging |
| `I` | Bridge → Ports | Inactive: no cable or no link |
| `IH` | Bridge → Ports | Both: no link now, but offloaded when there is one |
| `designated` | Bridge → Ports, Role | The port forwards normally. The role comes from RSTP, the protocol that stops switching loops |
| `R` | Interfaces, Wireless | Running: the link is up |
| `D` | Addresses, Leases, Bridge → VLANs, Firewall | Dynamic: made by the router, not typed in |
| `*` | Security Profiles | The default entry |
| `added by pvid` | Bridge → VLANs | Entry the router made from a PVID, here PVID 1 of the bridge itself |
| Current Tagged / Current Untagged | Bridge → VLANs | Ports in use now. Empty while VLAN filtering is off or the port has no link |
| `vlan-filtering is disabled` | Bridge → VLANs | A notice, not an error: the table exists but is not enforced |
| `special dummy rule to show fasttrack counters` | Firewall | A counter row RouterOS adds by itself; it filters nothing |
| `bound` | DHCP Client | The router received an address |
| `pwr-line1` | Switch → Ports | The port for MikroTik's power-line adapter; not used here |
| `TTL=64`, `TTL=249` | Ping | Time to live: every router on the way takes 1. The hAP lite answers with 64; `8.8.8.8` is several routers away |
| `(28) Operation timed out` | curl | The planned end of the test: `--max-time 30` stops it after 30 seconds |

## 🚀 Rebuild and verify

> Run on 2026-12-26 and captured in the screenshots shown (`recorded`). The steps use WinBox; the same settings as commands are in [Configuration](#-configuration). Passwords, MAC addresses, IPv6 addresses and the Windows user name are covered.

> [!WARNING]
> A wrong VLAN setting can cut your own access. Manage the router over Wi-Fi: `wlan1` is outside the bridge, so no VLAN step touches it.

**You need:** a hAP lite with an **empty** configuration (System → Reset Configuration, with **No Default Configuration** ticked; this erases the router), a laptop with Wi-Fi and an Ethernet port, one more cable to the home router, and WinBox.

### Setup: from empty to online

An empty router has no address, no Wi-Fi and no firewall. Connect the laptop to `ether3` and log in from WinBox → Neighbors by **MAC address**, the hardware address of the port, which works without any IP. Set an admin password first: System → Password (not captured).

1. **Name the router.** System → Identity: `hAP-lite`.

   ![hAP lite identity window with the name hAP-lite](<hAP lite - Identity.png>)

2. **Turn on the management Wi-Fi.** The password lives in a **security profile**; the wireless interface only refers to it. The mode must be `ap bridge` (access point): the hAP lite then offers a network instead of joining one.

   | Menu | Value |
   |---|---|
   | Wireless → Security Profiles → **New** | Name `MGMT`, Mode `dynamic keys`, WPA2 PSK, `aes ccm`, password `<WIFI_PASSWORD>` |
   | Wireless → `wlan1` | Enabled, Mode `ap bridge`, Band `2GHz-B/G/N`, SSID `MTCRE-LAB`, Security Profile `MGMT` |

   | Security profile | Wireless interface |
   |---|---|
   | ![hAP lite security profile with WPA2 PSK and aes ccm; name and password covered](<hAP lite - Security Profile.png>) | ![hAP lite wlan1 running in ap bridge mode on 2 GHz; MAC address covered](<hAP lite - Wireless AP.png>) |

3. **Give Wi-Fi clients an address.** IP → Addresses → **New**: `192.168.88.1/24` on `wlan1`. Then IP → DHCP Server → **DHCP Setup** on `wlan1`, with DNS server `192.168.88.1`. DHCP hands out addresses automatically; without it the laptop stays at "connecting".

   ✅ The laptop joins `MTCRE-LAB`. From here on, use WinBox at `192.168.88.1` over Wi-Fi.

   ![Windows Wi-Fi list: MTCRE-LAB connected, secured](<Laptop - Wi-Fi Connected.png>)

4. **Bring in the Internet.** Four settings are needed, each for its own reason:

   | Menu | Value | Why |
   |---|---|---|
   | IP → DHCP Client → **New** | `ether1`, Add Default Route `yes` | Gives the router an address and a way out |
   | IP → Firewall → NAT → **New** | Chain `srcnat`, Out. Interface `ether1`, Action `masquerade` | Hides the private networks behind the address of `ether1`, so replies find their way back |
   | IP → DNS | Allow Remote Requests ticked | Clients may ask the router to look up names |
   | IP → Firewall → Filter Rules | The four rules below | Keeps strangers on the WAN side out |

   | # | Chain | Match | Action |
   |---|---|---|---|
   | 1 | `input` (to the router) | Connection State: established, related, untracked | accept |
   | 2 | `input` | In. Interface `ether1` | drop |
   | 3 | `forward` (through the router) | Connection State: established, related, untracked | accept |
   | 4 | `forward` | In. Interface `ether1` | drop |

   Order matters: rules are read from top to bottom. Replies to your own traffic are accepted before the drop.

   ✅ The DHCP client shows `bound`.

   ![hAP lite DHCP client on ether1, status bound, address 192.168.1.15/24](<hAP lite - DHCP Client Bound.png>)

   | Filter rules | NAT |
   |---|---|
   | ![hAP lite firewall: accept and drop on input, accept and drop on forward](<hAP lite - Firewall Filter Rules.png>) | ![hAP lite NAT: one masquerade rule in chain srcnat](<hAP lite - NAT Masquerade.png>) |

5. **Create the bridge.** Bridge → **New**, Name `bridge1`. Then Bridge → Ports → **New** for `ether2`, `ether3` and `ether4`. Leave `ether1` (WAN) and `wlan1` (management) out.

   ✅ All three ports show `H`: a plain bridge runs in the switch chip.

   ![hAP lite bridge ports: ether3 flag H, ether4 and ether2 flags IH, all PVID 1](<hAP lite - Bridge Ports Default.png>)

6. **Look at the switch chip before changing it.** Switch → Settings, Switch → Ports, Switch → VLAN.

   ✅ Type `Atheros 8227`, every port `disabled`, VLAN table empty.

   | Type | Ports |
   |---|---|
   | ![hAP lite switch1, type Atheros 8227](<hAP lite - Switch Type.png>) | ![hAP lite switch ports: VLAN mode disabled, header leave as is, default VLAN ID 0 on every port](<hAP lite - Switch Ports Default.png>) |

   ![hAP lite switch VLAN table without entries](<hAP lite - Switch VLAN Table Empty.png>)

7. **Save a restore point** in New Terminal.

   ```routeros
   /system backup save name=before-LAB-11-hAP-lite
   /export file=before-LAB-11-hAP-lite
   ```

   ![hAP lite files before-LAB-11-hAP-lite.backup and before-LAB-11-hAP-lite.rsc](<hAP lite - Restore Point.png>)

### Part A: VLANs in the bridge

1. **Create the VLAN interfaces.** Interfaces → VLAN → **New**: `vlan10` with VLAN ID `10` and `vlan20` with VLAN ID `20`, both on `bridge1`. Through them RouterOS has a foot in each VLAN and can be its gateway, the router that clients use to reach other networks.

   ![hAP lite VLAN interfaces vlan10 and vlan20 running on bridge1](<hAP lite - VLAN Interfaces.png>)

2. **Add addresses and DHCP.** IP → Addresses → **New**: `192.168.110.1/24` on `vlan10`, `192.168.120.1/24` on `vlan20`. Then IP → DHCP Server → **DHCP Setup** once per VLAN interface, pool `.100–.199`, DNS server equal to the gateway.

   ![hAP lite addresses: ether1 dynamic, wlan1 192.168.88.1/24, vlan10 192.168.110.1/24, vlan20 192.168.120.1/24](<hAP lite - IP Addresses.png>)

   | DHCP servers | DHCP networks |
   |---|---|
   | ![hAP lite DHCP servers on wlan1, vlan10 and vlan20](<hAP lite - DHCP Servers.png>) | ![hAP lite DHCP networks 192.168.88.0/24, 192.168.110.0/24 and 192.168.120.0/24 with gateway and DNS](<hAP lite - DHCP Networks.png>) |

3. **Make `ether3` and `ether4` access ports.** Bridge → Ports → port → **VLAN** tab. A laptop sends frames without a tag; the PVID puts them in the right VLAN. "Priority tagged" is a tag with VLAN ID 0, which carries a priority but no VLAN.

   | Port | PVID | Frame Types | Ingress Filtering |
   |---|---|---|---|
   | `ether3` | `10` | admit only untagged and priority tagged | ticked |
   | `ether4` | `20` | admit only untagged and priority tagged | ticked |

   | ether3 | ether4 |
   |---|---|
   | ![hAP lite bridge port ether3: PVID 10, admit only untagged and priority tagged](<hAP lite - ether3 Access Port.png>) | ![hAP lite bridge port ether4: PVID 20, admit only untagged and priority tagged](<hAP lite - ether4 Access Port.png>) |

4. **Fill the bridge VLAN table.** Bridge → VLANs → **New**. `bridge1` is listed as a member of itself: that entry stands for the CPU. Without it `vlan10` and `vlan20` receive nothing.

   | VLAN IDs | Tagged | Untagged |
   |---|---|---|
   | `10` | `bridge1` | `ether3` |
   | `20` | `bridge1` | `ether4` |

   | VLAN 10 | VLAN 20 |
   |---|---|
   | ![hAP lite bridge VLAN 10: tagged bridge1, untagged ether3](<hAP lite - Bridge VLAN 10.png>) | ![hAP lite bridge VLAN 20: tagged bridge1, untagged ether4](<hAP lite - Bridge VLAN 20.png>) |

5. **Turn VLAN filtering on, last.** Bridge → `bridge1` → **VLAN** tab → tick **VLAN Filtering**. Until now the bridge ignored the PVIDs and the table.

   ![hAP lite bridge1 VLAN tab with VLAN Filtering ticked](<hAP lite - VLAN Filtering.png>)

   ✅ The flag `H` disappears from every port. The CPU now does the bridging.

   | Before | After |
   |---|---|
   | ![hAP lite bridge ports before filtering: flags H, IH, IH](<hAP lite - Bridge Ports Before Filtering.png>) | ![hAP lite bridge ports after filtering: no H flag](<hAP lite - Bridge Ports After Filtering.png>) |

   ✅ The Current columns fill in. The second image was taken with the laptop on `ether4`, so VLAN 10 shows no untagged port: `ether3` had no link.

   | Before | After |
   |---|---|
   | ![hAP lite bridge VLAN table with the notice vlan-filtering is disabled and empty current columns](<hAP lite - Bridge VLAN Table Before Filtering.png>) | ![hAP lite bridge VLAN table: VLAN 10 and 20 with bridge1 as current tagged, ether4 as current untagged in VLAN 20, dynamic VLAN 1](<hAP lite - Bridge VLAN Table.png>) |

6. **Test both ports.** Put the cable in `ether3`, then in `ether4`. In a Windows terminal run `ipconfig /renew "Ethernet"`, then the pings. The laptop is also on Wi-Fi, so `-S` sets the source address and makes the test use the VLAN address.

   ```powershell
   ping 192.168.110.1
   ping -S 192.168.110.199 8.8.8.8
   ```

   ✅ `ether3` gives `192.168.110.199`, `ether4` gives `192.168.120.199`; no ping is lost.

   | Test | ether3, VLAN 10 | ether4, VLAN 20 |
   |---|---|---|
   | Address | ![Laptop on ether3: 192.168.110.199, gateway 192.168.110.1](<Laptop - Bridge VLAN 10 Address.png>) | ![Laptop on ether4: 192.168.120.199, gateway 192.168.120.1](<Laptop - Bridge VLAN 20 Address.png>) |
   | Gateway | ![Ping 192.168.110.1: 4 of 4, TTL 64](<Laptop - Bridge VLAN 10 Ping Gateway.png>) | ![Ping 192.168.120.1: 4 of 4, TTL 64](<Laptop - Bridge VLAN 20 Ping Gateway.png>) |
   | Internet | ![Ping 8.8.8.8 from 192.168.110.199: 4 of 4, TTL 249](<Laptop - Bridge VLAN 10 Ping Internet.png>) | ![Ping 8.8.8.8 from 192.168.120.199: 4 of 4, TTL 249](<Laptop - Bridge VLAN 20 Ping Internet.png>) |

   ✅ Each address came from its own DHCP server.

   ![hAP lite DHCP leases: 192.168.88.253 from dhcp1, 192.168.110.199 from dhcp2, 192.168.120.199 from dhcp3; MAC addresses covered](<hAP lite - DHCP Leases.png>)

### Part B: the same VLANs in the switch chip

The VLAN interfaces, addresses and DHCP servers stay as they are. Only the place where the VLANs are separated changes.

1. **Turn bridge VLAN filtering off.** Bridge → `bridge1` → **VLAN** tab → untick **VLAN Filtering**. The PVIDs and the bridge VLAN table may stay; the bridge ignores them again.

   ✅ The flag `H` is back on all ports.

   ![hAP lite bridge ports with filtering off: flags IH, H, IH](<hAP lite - Bridge Ports Offloaded Again.png>)

2. **Fill the switch VLAN table.** Switch → VLAN → **New**. `switch1 cpu` must be a member of both VLANs: it is the only way from the chip to `vlan10` and `vlan20`.

   | VLAN ID | Ports |
   |---|---|
   | `10` | `ether3`, `switch1 cpu` |
   | `20` | `ether4`, `switch1 cpu` |

   ![hAP lite switch VLAN table: VLAN 10 with ether3 and switch1 cpu, VLAN 20 with ether4 and switch1 cpu](<hAP lite - Switch VLAN Table.png>)

3. **Set the ports, after the table.** Switch → Ports. On the way in, Default VLAN ID adds the tag; on the way out, `always strip` removes it, because a laptop does not expect one. The CPU port leaves tags as they are: RouterOS needs them to tell `vlan10` from `vlan20`.

   | Port | VLAN Mode | VLAN Header | Default VLAN ID |
   |---|---|---|---|
   | `ether3` | `secure` | `always strip` | `10` |
   | `ether4` | `secure` | `always strip` | `20` |
   | `switch1 cpu` | `secure` | `leave as is` | `0` |

   ![hAP lite switch ports: ether3 secure, always strip, 10; ether4 secure, always strip, 20; switch1 cpu secure, leave as is, 0](<hAP lite - Switch Ports Secure.png>)

   ✅ `H` is still there: the VLANs now work in hardware.

   ![hAP lite bridge ports with the switch VLAN table in use: flags IH, H, IH](<hAP lite - Bridge Ports With Switch VLAN.png>)

4. **Repeat the tests from part A.** Move the cable and renew the address each time.

   ✅ The results match part A. The Internet also works with `switch1 cpu` on `secure`, although `ether1` is not in the VLAN table.

   | Test | ether3, VLAN 10 | ether4, VLAN 20 |
   |---|---|---|
   | Address | ![Laptop on ether3: 192.168.110.199, gateway 192.168.110.1](<Laptop - Switch VLAN 10 Address.png>) | ![Laptop on ether4: 192.168.120.199, gateway 192.168.120.1](<Laptop - Switch VLAN 20 Address.png>) |
   | Gateway | ![Ping 192.168.110.1: 4 of 4, TTL 64](<Laptop - Switch VLAN 10 Ping Gateway.png>) | ![Ping 192.168.120.1: 4 of 4, TTL 64](<Laptop - Switch VLAN 20 Ping Gateway.png>) |
   | Internet | ![Ping 8.8.8.8 from 192.168.110.199: 4 of 4, TTL 249](<Laptop - Switch VLAN 10 Ping Internet.png>) | ![Ping 8.8.8.8 from 192.168.120.199: 4 of 4, TTL 249](<Laptop - Switch VLAN 20 Ping Internet.png>) |

5. **Save this state** in New Terminal. Part C ends by loading it again.

   ```routeros
   /export file=LAB-11-hAP-lite
   /system backup save name=LAB-11-hAP-lite
   ```

### Part C: what does each method cost?

Pinging the gateway or the Internet cannot show the difference, because that traffic always goes to the CPU. So this part puts the home router and the laptop in **one** VLAN, on `ether2` and `ether3`. The hAP lite is then only a switch between them.

**C1. Through the switch chip**

1. Switch → VLAN → **New**: VLAN ID `30`, Ports `ether2`, `ether3`. This time **without** `switch1 cpu`, because RouterOS has no business in this VLAN.
2. Switch → Ports: `ether2` and `ether3` both `secure`, `always strip`, `30`.

   | VLAN table | Ports |
   |---|---|
   | ![hAP lite switch VLAN table with VLAN 30 on ether2 and ether3](<hAP lite - Switch VLAN 30.png>) | ![hAP lite switch ports: ether2 and ether3 secure, always strip, default VLAN ID 30](<hAP lite - Switch Ports VLAN 30.png>) |

3. Move the home router's cable from `ether1` to `ether2`, keep the laptop on `ether3`, and run `ipconfig /renew "Ethernet"`.

   ✅ The laptop now gets its address from the **home router**, straight through VLAN 30.

   ![Laptop in VLAN 30: 192.168.1.11 with gateway 192.168.1.1; IPv6 addresses covered](<Laptop - VLAN 30 Address.png>)

4. Tools → Profile → **Start** shows the CPU use per task. Note it at rest, then during a 30-second download. Replace `192.168.1.11` with your laptop's cable address, so the download does not take the Wi-Fi.

   ```powershell
   curl.exe -Z --interface 192.168.1.11 --max-time 30 -o NUL https://proof.ovh.net/files/1Gb.dat
   ```

   `-Z` allows parallel downloads and `-o NUL` throws the data away. The recorded run listed the same file four times; the server answered only one of them, so one is enough.

   ✅ The CPU does not move: 2.5% at rest, 2.5% during the download. `kernel` stays at 0.0.

   | At rest | During the download |
   |---|---|
   | ![hAP lite Profile at rest, switch chip: total 2.5](<hAP lite - Profile Switch Chip Idle.png>) | ![hAP lite Profile during the download, switch chip: total 2.5, kernel 0.0](<hAP lite - Profile Switch Chip Download.png>) |

   ✅ 137,836,012 bytes in 30 seconds, about 37 Mbps.

   ![curl result: 137836012 bytes received in 30000 milliseconds on one connection, three others timed out](<Laptop - Download Through Switch Chip.png>)

**C2. Through the bridge**

1. Switch → Ports: set `ether2`, `ether3` and `switch1 cpu` back to `disabled`, `leave as is`, `0`. `ether4` has no cable in this test, so its row plays no part.
2. Bridge → Ports: PVID `30` on `ether2` and `ether3`. No entry in Bridge → VLANs is needed, because RouterOS adds untagged members from the PVID.
3. Bridge → `bridge1` → **VLAN** tab → tick **VLAN Filtering**.

   ✅ Same VLAN, same cables, but no `H`.

   | Switch ports | Bridge ports |
   |---|---|
   | ![hAP lite switch ports: ether2, ether3 and switch1 cpu disabled](<hAP lite - Switch Ports VLAN Off.png>) | ![hAP lite bridge ports: ether2 and ether3 PVID 30, no H flag](<hAP lite - Bridge Ports VLAN 30.png>) |

4. Run the same download.

   ✅ The CPU goes from 3.5% to 8.5%. The extra work appears under `kernel` (1.0 to 6.5), not under `bridging`.

   | At rest | During the download |
   |---|---|
   | ![hAP lite Profile at rest, bridge: total 3.5, kernel 1.0](<hAP lite - Profile Bridge Idle.png>) | ![hAP lite Profile during the download, bridge: total 8.5, kernel 6.5](<hAP lite - Profile Bridge Download.png>) |

   ✅ 70 MB after 16 seconds: again about 37 Mbps, so the two runs can be compared.

   ![curl during the bridge test: 70.0M downloaded after 16 seconds](<Laptop - Download Through Bridge.png>)

**C3. Back to part B**

Move the home router's cable back to `ether1`. Files → `LAB-11-hAP-lite.backup` → **Restore**; the router reboots.

✅ The switch VLAN table holds only VLAN 10 and 20 again, and the laptop on `ether3` is back in VLAN 10. The two switch screenshots in part B were taken after this restore.

![Laptop after the restore: 192.168.110.199, gateway 192.168.110.1](<Laptop - Address After Restore.png>)

**Reset:** restore `before-LAB-11-hAP-lite.backup` in the same way to return to the state before part A.

## 🔧 Configuration

The same settings as RouterOS commands, matching the export. WinBox was used for these steps, so the commands are `traced`; the backups, exports, pings and downloads were typed in this run.

### 1. Setup

```routeros
/system identity set name=hAP-lite
/interface wireless security-profiles
add name=MGMT mode=dynamic-keys authentication-types=wpa2-psk wpa2-pre-shared-key="<WIFI_PASSWORD>"
/interface wireless set wlan1 disabled=no mode=ap-bridge band=2ghz-b/g/n ssid=MTCRE-LAB security-profile=MGMT
/ip address add address=192.168.88.1/24 interface=wlan1
/ip pool add name=pool-mgmt ranges=192.168.88.2-192.168.88.254
/ip dhcp-server add name=dhcp1 interface=wlan1 address-pool=pool-mgmt
/ip dhcp-server network add address=192.168.88.0/24 gateway=192.168.88.1 dns-server=192.168.88.1
/ip dhcp-client add interface=ether1
/ip dns set allow-remote-requests=yes
/ip firewall filter
add chain=input action=accept connection-state=established,related,untracked
add chain=input action=drop in-interface=ether1
add chain=forward action=accept connection-state=established,related,untracked
add chain=forward action=drop in-interface=ether1
/ip firewall nat add chain=srcnat action=masquerade out-interface=ether1
/interface bridge add name=bridge1
/interface bridge port
add bridge=bridge1 interface=ether2
add bridge=bridge1 interface=ether3
add bridge=bridge1 interface=ether4
```

### 2. Part A: bridge VLAN filtering

```routeros
/interface vlan add name=vlan10 interface=bridge1 vlan-id=10
/interface vlan add name=vlan20 interface=bridge1 vlan-id=20
/ip address add address=192.168.110.1/24 interface=vlan10
/ip address add address=192.168.120.1/24 interface=vlan20
/ip pool add name=pool-vlan10 ranges=192.168.110.100-192.168.110.199
/ip pool add name=pool-vlan20 ranges=192.168.120.100-192.168.120.199
/ip dhcp-server add name=dhcp2 interface=vlan10 address-pool=pool-vlan10
/ip dhcp-server add name=dhcp3 interface=vlan20 address-pool=pool-vlan20
/ip dhcp-server network add address=192.168.110.0/24 gateway=192.168.110.1 dns-server=192.168.110.1
/ip dhcp-server network add address=192.168.120.0/24 gateway=192.168.120.1 dns-server=192.168.120.1
/interface bridge port
set [find interface=ether3] pvid=10 frame-types=admit-only-untagged-and-priority-tagged
set [find interface=ether4] pvid=20 frame-types=admit-only-untagged-and-priority-tagged
/interface bridge vlan
add bridge=bridge1 vlan-ids=10 tagged=bridge1 untagged=ether3
add bridge=bridge1 vlan-ids=20 tagged=bridge1 untagged=ether4
/interface bridge set bridge1 vlan-filtering=yes

# Check
/interface bridge port print
/interface bridge vlan print
```

### 3. Part B: switch chip VLAN table

```routeros
/interface bridge set bridge1 vlan-filtering=no
/interface ethernet switch vlan
add switch=switch1 vlan-id=10 ports=ether3,switch1-cpu
add switch=switch1 vlan-id=20 ports=ether4,switch1-cpu
/interface ethernet switch port
set ether3 vlan-mode=secure vlan-header=always-strip default-vlan-id=10
set ether4 vlan-mode=secure vlan-header=always-strip default-vlan-id=20
set switch1-cpu vlan-mode=secure vlan-header=leave-as-is default-vlan-id=0

# Check
/interface ethernet switch vlan print
/interface ethernet switch port print
```

### 4. Part C: one VLAN, both methods

```routeros
# C1: switch chip
/interface ethernet switch vlan add switch=switch1 vlan-id=30 ports=ether2,ether3
/interface ethernet switch port
set ether2 vlan-mode=secure vlan-header=always-strip default-vlan-id=30
set ether3 vlan-mode=secure vlan-header=always-strip default-vlan-id=30

# C2: bridge
/interface ethernet switch port
set ether2 vlan-mode=disabled vlan-header=leave-as-is default-vlan-id=0
set ether3 vlan-mode=disabled vlan-header=leave-as-is default-vlan-id=0
set switch1-cpu vlan-mode=disabled
/interface bridge port set [find interface=ether2] pvid=30
/interface bridge port set [find interface=ether3] pvid=30
/interface bridge set bridge1 vlan-filtering=yes

# Measure
/tool profile
```

## 📊 Results

Recorded on 2026-12-26.

| Test | Expected | Recorded |
|---|---|---|
| Switch chip type | Atheros 8227 | ✅ `Atheros 8227` |
| Plain bridge | Flag `H` | ✅ `H` on `ether2`, `ether3`, `ether4` |
| Part A: addresses | `.110.x` on `ether3`, `.120.x` on `ether4` | ✅ `192.168.110.199`, `192.168.120.199` |
| Part A: gateway and `8.8.8.8` | Replies | ✅ 4/4 for each ping, on both ports |
| Part A: flag `H` | Gone | ✅ Gone from all ports |
| Part B: addresses and pings | Same as part A | ✅ Same addresses, 4/4 for each ping |
| Part B: flag `H` | Present | ✅ Present on all ports |
| Part C: one VLAN through the hAP lite | Address from the home router | ✅ `192.168.1.11` |

**CPU use in part C** (Tools → Profile, in percent):

| Method | At rest | During the download | Increase | Average speed |
|---|---|---|---|---|
| Switch chip | 2.5 | 2.5 | **0** | ≈ 37 Mbps over 30 s |
| Bridge VLAN filtering | 3.5 | 8.5 | **5.0** | ≈ 37 Mbps over the first 16 s |

The bridge value is the reading about 8 seconds into the download; one 4 seconds later was 8.0. An earlier reading of 17.5 is left out because 7.5 of it was `interface-mgmt`, which is not traffic.

## 🛠️ Troubleshooting

These are checks for likely mistakes.

| Symptom | Likely cause | Check / fix |
|---|---|---|
| The Wi-Fi network does not appear | `wlan1` is disabled or in a `station` mode, which joins networks | Enable it, Mode `ap bridge` |
| Wi-Fi connects but WinBox does not reach `192.168.88.1` | No DHCP server on `wlan1`, or Windows switched to another network | `ipconfig` must show `192.168.88.x`; reconnect to `MTCRE-LAB` |
| Laptop shows `169.254.x.x` | No DHCP answer: Windows invented an address itself | The port must be in the right VLAN: Switch → VLAN in part B, PVID in part A |
| DHCP fails on both VLANs | The CPU is not a member | `bridge1` tagged (part A), `switch1 cpu` in Ports (part B) |
| `H` does not come back in part B | VLAN filtering is still on | Bridge → `bridge1` → VLAN tab |
| Pings to `8.8.8.8` succeed with the cable unplugged | Windows used the Wi-Fi | Use `ping -S <cable address>` |
| VLANs work but Internet names do not | DNS is not open for clients | IP → DNS → Allow Remote Requests |
| The bridge test shows no extra CPU use | The download took the Wi-Fi, or `H` is still there | `--interface <cable address>`; check Bridge → Ports |

## ⚠️ Limitations

- The test speed was about 37 Mbps, less than the 100 Mbps the ports can carry. The CPU cost at full speed was not measured.
- Each CPU value is a single reading from Profile, not an average over many runs.
- The bridge download was captured after 16 of its 30 seconds; its final total was not recorded.
- No firewall rule separates VLAN 10, VLAN 20 and the management network, so the router will route between them. Traffic between the VLANs was not tested.
- Both VLANs use access ports. A trunk to a second hardware switch was not tested.
- The results hold for the Atheros 8227. Other switch chips can offload bridge VLAN filtering; check the manual for the model.

## 💡 Lessons learned

- On the hAP lite one checkbox, VLAN Filtering, moves all bridging from the chip to the CPU. The flag `H` shows it at once.
- Both methods give the client the same network. The difference is only visible in the flag and in the CPU use.
- The CPU needs to be a member of a VLAN only when RouterOS has a job there, such as gateway or DHCP server. VLAN 30 had none and worked without it.
- To compare switching methods, measure traffic that can stay in the chip. Routed traffic uses the CPU either way.
- In Profile the cost of bridging in software showed up as `kernel`, not as `bridging`.
- A management path outside the bridge makes VLAN work safe to try.

## 📖 Glossary

| Term | Meaning |
|---|---|
| **VLAN** | A separate network sharing the same switch, identified by a number. |
| **Frame** | The unit of data on an Ethernet cable. |
| **Tag** | A label in the frame that holds the VLAN number. |
| **Access / trunk port** | Carries one VLAN untagged / several VLANs tagged. |
| **Bridge** | A switch made in software inside the router. |
| **Bridge VLAN filtering** | RouterOS feature that makes a bridge separate VLANs. |
| **Switch chip** | Hardware that moves frames between ports without the CPU. |
| **Hardware offload** | Letting the switch chip do the work of the bridge; flag `H`. |
| **CPU** | The router's processor. |
| **`switch1 cpu`** | The internal port between the switch chip and the CPU. |
| **PVID / Default VLAN ID** | The VLAN given to untagged frames, in the bridge / in the switch chip. |
| **Ingress filtering** | Dropping frames of a VLAN the port does not belong to. |
| **RouterBOARD** | MikroTik's own router hardware. |
| **WAN** | The side of the router that faces the Internet. |
| **Gateway** | The router a device uses to reach other networks. |
| **DHCP** | Protocol that hands out IP addresses automatically. |
| **DNS** | The service that turns names into IP addresses. |
| **NAT / masquerade** | Replacing private source addresses with the router's own address. |
| **SSID / WPA2 PSK** | The name of a Wi-Fi network / protection by a shared password. |
| **MAC address** | The hardware address of a network card. |
| **Mbps** | Million bits per second. |

## 🗂️ Files

| File | Content |
|---|---|
| [`Topology.png`](Topology.png) | Diagram of the cabling in all parts |
| [`LAB-11-hAP-lite.rsc`](LAB-11-hAP-lite.rsc) | Router export at the end of part B, which is also the final state |
| `*.png` | Screenshots of each step, named `<device> - <what it shows>.png` |

In the export the serial number, software ID and time zone are placeholders, and the security profile is renamed to `MGMT`. RouterOS leaves the Wi-Fi password out of exports, so set it by hand after an import.

## ⬅️ Back to index

[All labs](../README.md) · Previous: [LAB-10](../LAB-10%20VLAN%2C%20Managed%20Switch%20and%20QinQ/) · Next: [LAB-12 — OSPF Single Area](../LAB-12%20OSPF%20Single%20Area/)
