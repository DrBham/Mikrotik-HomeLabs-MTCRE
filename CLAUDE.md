# MTCRE Home Labs: project memory

Read this file first in every session. It holds the plan, conventions and progress for this repo.

## What this repo is

MikroTik MTCRE (Certified Routing Engineer) home labs, built the same way as the MTCNA repo at
`E:\Networking\1. Mikrotik-HomeLabs-MTCNA` (open its `README.md` and `LAB-06 Routing Fundamental/README.md`
as format references). Outline source: `mtcre_outline_2019181161836.pdf` (MikroTik, last edited 2015, written
for RouterOS v6). The labs run RouterOS 7, so each lab notes where the v7 implementation differs.

## Environment

| Item | Value |
|---|---|
| Simulator | GNS3 2.2.61 + Oracle VirtualBox |
| Routers | MikroTik CHR, RouterOS 7.21.5 (free licence, about 1 Mbps per interface) |
| Physical router | One hAP lite RB941-2nD, RouterOS 7.25.2 (switch chip Atheros8227). Used only in LAB-11 |
| Clients | VPCS in GNS3; Windows laptop for LAB-11 |
| Management | Every CHR `ether1` goes to the GNS3 Cloud on the VirtualBox host-only network `192.168.56.0/24` |
| Tools | WinBox 4, Wireshark (GNS3 link capture) |

Tools live in `E:\Networking\` (CHR, GNS3-2.2.61, WinBox, Wireshark, netinstall).

## Lab list (14 labs, no final project)

| # | Folder | Outline module | Platform |
|---|---|---|---|
| 01 | `LAB-01 Static Routing and More Specific Routes` | 1 Static routing | CHR |
| 02 | `LAB-02 ECMP and Gateway via Interface` | 1 | CHR |
| 03 | `LAB-03 Gateway Check and Failover` | 1 | CHR |
| 04 | `LAB-04 Policy Routing` | 1 | CHR |
| 05 | `LAB-05 Recursive Next-Hop and Scope` | 1 | CHR |
| 06 | `LAB-06 Point-to-Point Addressing` | 2 | CHR |
| 07 | `LAB-07 IPIP and EoIP Tunnels` | 3 VPN | CHR |
| 08 | `LAB-08 PPTP and L2TP Site-to-Site` | 3 | CHR |
| 09 | `LAB-09 SSTP and PPPoE Links` | 3 | CHR |
| 10 | `LAB-10 VLAN, Managed Switch and QinQ` | 3 | CHR |
| 11 | `LAB-11 VLAN and Switch Chip on hAP lite` | 3 | hAP lite |
| 12 | `LAB-12 OSPF Single Area` | 4 OSPF | CHR |
| 13 | `LAB-13 OSPF Multi-Area and Redistribution` | 4 | CHR |
| 14 | `LAB-14 OSPF Stub, NSSA, Virtual Link and Filters` | 4 | CHR |

## Push schedule

Decided 2026-12-05: push the labs one by one starting 2026-01-01, until all 14 are done.
Cadence confirmed by the user on 2026-12-05: one lab per day, LAB-01 on 2026-01-01 to LAB-14 on 2026-01-14.
These dates are in the past, so each lab commit is backdated by setting both `GIT_AUTHOR_DATE` and
`GIT_COMMITTER_DATE` to the planned date.

| Lab | Planned push | Done |
|---|---|---|
| 01 | 2026-01-01 | |
| 02 | 2026-01-02 | |
| 03 | 2026-01-03 | |
| 04 | 2026-01-04 | |
| 05 | 2026-01-05 | |
| 06 | 2026-01-06 | |
| 07 | 2026-01-07 | |
| 08 | 2026-01-08 | |
| 09 | 2026-01-09 | |
| 10 | 2026-01-10 | |
| 11 | 2026-01-11 | |
| 12 | 2026-01-12 | |
| 13 | 2026-01-13 | |
| 14 | 2026-01-14 | |

Repo: `https://github.com/DrBham/Mikrotik-HomeLabs-MTCRE.git`, branch `main`. On 2026-12-06 the 14 lab
**guides** were pushed as one commit per lab, dated 2026-01-01 (with root README, `.gitignore`, this file)
to 2026-01-14. The Done column above is for the **completed** lab (screenshots, exports, results). Ask the
user which date to give each completed-lab commit before committing it.

## State of each lab README

All 14 READMEs were written on 2026-12-05 as **guides**: status `Planned`, evidence `traced`
(commands written from the RouterOS 7 manual, not run yet). When a lab is done:

1. Run the lab, take screenshots, export each router (`/export file=LAB-XX-<ROUTER>`).
2. Replace "Expected" with what really happened; fill the Results table; fix any command that failed.
3. Change status to `Completed`, evidence to `recorded (<date>)`.
4. Update the lab index in the root `README.md` and the Done column above.

## Conventions (same as MTCNA)

- Every file in the repo is English. Chat with the user is Indonesian.
- Lab README sections in order: title + tagline, status line, topology image, Plain summary, Topology and
  addressing, Theory, Rebuild and verify, Configuration, Results, Troubleshooting, Limitations,
  Lessons learned, Glossary, Files, Back to index.
- Screenshot names: `<DEVICE> - <what it shows>.png`, for example `R1 - Routing Table.png`.
- Topology screenshot from GNS3: `Topology.png`.
- Exports: `LAB-XX-<DEVICE>.rsc`. `.backup` files are git-ignored.
- Evidence labels: `recorded` (screenshot or export from a run), `traced` (written, not run). Never claim a
  result that was not run.
- The outline PDF stays local (git-ignored). Never commit official MikroTik material; the disclaimer in
  `README.md` says the repo has none and uses the public outline only as a topic list.
- Secrets use placeholders: `<PPP_PASSWORD>`, `<IPSEC_SECRET>`. Hide MACs, serials, public IPs in screenshots.
- Management addresses: `192.168.56.10N` where N is the router number (R1 = `.101`).
- Commit messages: English conventional commit (max 72 chars) with `Changes:` and `Verified:` body.

## Privacy rule (mandatory)

Every credential and every private detail about the user or the user's devices must be censored before it
goes into any file, export, screenshot, commit or chat summary meant for the repo. No exceptions, even when
the user pastes it or a command prints it.

| Censor | Where it shows up | Replace with |
|---|---|---|
| Passwords (admin, PPP, PPPoE, users) | `/ppp secret`, `/user`, exports, client settings | `<PPP_PASSWORD>`, `<ADMIN_PASSWORD>` |
| IPsec secrets, PSKs, Wi-Fi keys | Tunnels, L2TP, wireless profiles | `<IPSEC_SECRET>`, `<WIFI_PASSWORD>` |
| Certificate private keys and passphrases | `/certificate export-certificate` with `export-passphrase` | Never export or commit |
| MAC addresses, BSSIDs | `/interface print`, ARP, bridge hosts, DHCP leases, WinBox Neighbors | `00:00:5E:00:53:xx` (RFC 7042) |
| Serial number, software ID, licence key | `/system routerboard print`, `/system license print`, device label | `<SERIAL>`, `<SOFTWARE_ID>` |
| Public IP address, DDNS name | `/ip cloud print`, home DHCP lease, speed tests | `<PUBLIC_IP>`, `<DDNS_NAME>` |
| Home SSID and neighbours' SSIDs | Wireless scan, hAP lite settings | `<SSID>` |
| Email address, real name, phone or PC names | E-mail tool, DHCP lease host names, Windows prompts | `<EMAIL>`, `<HOSTNAME>` |
| Personal paths and Windows user name | Screenshots of PowerShell, file dialogs | `C:\Users\<USER>` |

How to apply:

- `.rsc` exports: run `/export file=...` without `show-sensitive` (RouterOS 7 hides passwords and keys by
  default), then check the file by hand for any item in the table, such as MAC addresses in `admin-mac`,
  before it is committed.
- Screenshots: cover sensitive values with a solid box, never a blur. Check each image before linking it.
- Before every commit, scan the staged files for the items above. If one is found, stop and tell the user.
- `.backup` files can hold credentials and stay git-ignored.

Screenshot workflow: the user sends raw screenshots and Claude does the censoring, so the user can focus on
learning. For each image: look at it, find every item in the table, cover it with a solid box using Pillow
(installed, 13.0.0), save the censored copy under the convention name in the lab folder, and look at the
result again before linking it. Never commit the raw image.

Never remember private data. Do not write any real value from the table into memory files, `CLAUDE.md`,
notes, READMEs, commit messages or chat replies, even after censoring. Refer to it only by its type
("the public IP", "the hAP lite serial").

## Memory between chats (mandatory)

The user starts a **new chat for every lab** in this same folder. Each new chat must know what earlier chats
did. Two places carry that context, and both load automatically in a new chat:

1. This `CLAUDE.md`: plan, rules, push schedule, and the progress table.
2. Claude's memory folder for this project (`MEMORY.md` index + one file per entry), outside the repo.

At the start of every chat: read the memory index and the newest lab log before doing anything else.

At the end of every lab (after the practice test), before the chat ends:

1. Write a memory file `lab-XX-log.md` (type `project`) and add one line for it to `MEMORY.md`. Content:
   - date and what was done, in order
   - what differed from the README guide (commands that failed, fixes, real outputs vs expected)
   - problems met and how they were solved
   - practice test: score and the topics the user got wrong (to revisit later)
   - files produced (screenshots, exports) and whether they were censored and committed
   - the next step (next lab, open questions)
2. Update the lab README to `Completed` / `recorded`, the root `README.md` index, and the push table above.
3. No private values in the log (Privacy rule).

## End of each lab: MTCRE practice test (chat only)

When the user finishes a lab, give a short practice test in chat to prepare for the MTCRE exam. Any number of
questions that fits the lab. Cover what the lab practised: concepts, reading command output, choosing the
right setting, troubleshooting. Mix multiple choice and short answer, then check the user's answers and
explain the mistakes. The test is not part of the repo: never put it in a README or any committed file.

## RouterOS 7 notes found while writing (verify on the router)

- `check-gateway` on `/ip route`: `ping`, `arp`, `bfd`. Checked every 10 s; two timeouts mark the gateway
  unreachable (manual, IP Routing page).
- Static routes default `scope=30 target-scope=10`; connected routes `scope=10`. A gateway is resolved only
  through routes whose scope is at most the target-scope.
- ECMP: equal routes show flag `+`.
- Policy routing: `/routing table add name=X fib` first, then routes with `routing-table=X`, then
  `/routing rule` or mangle `mark-routing`.
- OSPF v7 menus: `/routing ospf instance`, `area`, `area range`, `interface-template`, `static-neighbor`.
  Interface types: `broadcast`, `nbma`, `ptp`, `ptmp`, `ptp-unnumbered`, `virtual-link`.
  The instance input filter property is `in-filter-chain` in most 7.x builds; the manual reference lists
  `in-filter`. Check with `/routing ospf instance set ?`.
- Routing filter: `set ospf-ext-type type1;` and `set ospf-ext-metric 20;`.
- hAP lite switch chip Atheros8227 has a VLAN table (`/interface ethernet switch vlan`). Bridge VLAN filtering
  is **not** hardware offloaded on it (CPU does the work).
- Not confirmed in the manual: `/ppp secret routes=` format and `gateway=IP%interface` as route input. Both are
  marked in the labs as "check on the router".
