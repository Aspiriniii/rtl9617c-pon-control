<div align="center">

# 📡 rtl9617c-pon-control

**Native PON Authentication, EPON OAM / ITU-T G.988 OMCI Stack & Optical Control Suite for Realtek RTL9617C (Taurus)**

[简体中文](README.md) | **English**

[![License: GPL-2.0](https://img.shields.io/badge/License-GPL--2.0-blue.svg)](LICENSE)
[![Target: RTL9617C](https://img.shields.io/badge/Target-RTL9617C%20(Taurus)-brightgreen.svg)](https://github.com/crysister/rtl9617c-packages/blob/main/README_EN.md)
[![Protocols: 10G EPON / XG-PON](https://img.shields.io/badge/PON-10G--EPON%20(Asymmetric)%20%7C%20XG--PON-blueviolet.svg)](#key-highlights)
[![OpenWrt / ImmortalWrt](https://img.shields.io/badge/OpenWrt%20%2F%20ImmortalWrt-6.18-orange.svg)](#installation--build)

*100% open-source native userspace PON control plane: completely replaces proprietary vendor `omcid` / `oamd` blobs with live hardware support for 10G EPON (Asymmetric) and XG-PON.*

</div>

---

## ✨ Key Highlights

- **🔓 100% Open-Source Native Protocol Stack**: Zero reliance on proprietary Realtek SDK daemons or ISP binary blobs. Built cleanly in C11 + Rust (statically linked `librtl9617c_omci.a`) implementing EPON OAM and ITU-T G.988 OMCI natively.
- **🌐 Verified 10G EPON (Asymmetric) & XG-PON Control**: One unified control plane drives both OAM and OMCI, automatically applying OLT registration and service provisioning from UCI (supported boards such as PT1500-H10 / H01 and TYFZA1 use 10G asymmetric laser heads physically supporting **10G EPON Asymmetric** and **XG-PON**; underlying protocol code remains extensible for other PON modes on compatible optics).
- **🛡️ Complete ISP Identity & Authentication**: Built-in `pon-identity` supports LOID / Password, ITU-T Serial Number, ONU MAC, and CTC extended authentication (including SHA-256 verification) for major carrier OLTs.
- **⚡ Lightweight LED & Interface Integration**: Ships with `pon-leds` (`ucode` optical/LOS/Internet LED state machine) and `89-rtl9617c-lan-ports` (deterministic LAN interface naming) with minimal RAM and CPU footprint.
- **📊 Full Visual Control Plane**: Pairs seamlessly with [luci-app-rtl9617c-pon](https://github.com/crysister/luci-app-rtl9617c-pon/blob/main/README_EN.md) for live BOSA optical DDMI telemetry, OAM/OMCI provisioning, and one-click diagnostics.

---

## 🖼️ Live Hardware Showcase (with `luci-app-rtl9617c-pon`)

<div align="center">
  <img src="docs/images/en/pon-status.png" alt="RTL9617C Live 10G EPON Registration & Optical DDMI Telemetry" width="95%" />
  <br />
  <sub>Youhua PT1500-H10 live 10G EPON (Asymmetric) registration, OLT CTC provisioning, and real-time A2h optical DDMI telemetry</sub>
</div>

---

## 🏗️ Architecture & Components

```mermaid
flowchart LR
    UCI["/etc/config/pon<br/>Unified UCI Config"] --> INIT["/etc/init.d/pon<br/>Service Orchestrator"]
    INIT --> ID["pon-identity<br/>SN / MAC / LOID Provisioning"]
    INIT --> OAMD["pon-oamd (C11)<br/>10G-EPON CTC OAM"]
    INIT --> OMCID["pon-omcid (C11 + Rust)<br/>XG-PON / ITU-T G.988 OMCI"]
    OAMD --> DRV["RTL9617C Kernel PON Driver<br/>4f5500000.pon"]
    OMCID --> DRV
    ID --> DRV
    DRV --> STATUS["pon-status CLI &<br/>pon-leds.uc LEDs"]
    DRV --> LUCI["luci-app-rtl9617c-pon<br/>Web Management UI"]
```

| Component | Path | Description |
| :--- | :--- | :--- |
| **`pon-oamd`** | `/usr/sbin/pon-oamd` | 10G EPON (Asymmetric) OAM daemon with CTC extended discovery, LOID/MAC auth, and VLAN port provisioning |
| **`pon-omcid`** | `/usr/sbin/pon-omcid` | XG-PON / ITU-T G.988 OMCI daemon backed by the open-source Rust `omci` library (MIB / Schema / Provisioning) |
| **`pon-identity`** | `/usr/sbin/pon-identity` | ONU identity configurator (MAC, PON SN, LOID, and password digest injection) |
| **`pon-status`** | `/usr/sbin/pon-status` | Fast CLI query tool for optical link state, activation stage, and BOSA temperature/power |
| **`pon-leds.uc`** | `/usr/share/rtl9617c/pon-leds.uc` | Lightweight `ucode` LED controller tracking PON registration, RX LOS, and WAN link |
| **`89-rtl9617c-lan-ports`** | `/etc/uci-defaults/89-rtl9617c-lan-ports` | First-boot LAN port naming normalization |
| **`90-rtl9617c-pon-mode`** | `/etc/uci-defaults/90-rtl9617c-pon-mode` | First-boot per-board line mode correction (Tianyi TYFCA1 only: `epon-d10g` → `gpon`, once) |

---

## 🚀 Installation & Build

> [!IMPORTANT]
> **Required Main Tree**: To build **OpenWrt**, you **must** use [**lyq1996/rtl9617c-openwrt**](https://github.com/lyq1996/rtl9617c-openwrt) (`refactor` branch). To build **ImmortalWrt**, use [**crysister/rtl9617c-immortalwrt**](https://github.com/crysister/rtl9617c-immortalwrt). Both trees include the RTL9617C SoC kernel drivers and pre-configure the `rtl9617c-packages` feed (vanilla upstream OpenWrt does not yet include the `rtl9617c` target).

Add the unified feed to `feeds.conf.default` (if not already present):

```text
src-git rtl9617c https://github.com/crysister/rtl9617c-packages.git
```

Update and install:

```sh
./scripts/feeds update rtl9617c
./scripts/feeds install -a -p rtl9617c
```

Select in `make menuconfig`:
- `Network → rtl9617c-pon-control`
- *(Recommended)* `LuCI → Applications → luci-app-rtl9617c-pon`

> **Host Build Dependency**: `pon-omcid` cross-compiles a Rust static library (default target `aarch64-unknown-linux-musl`); ensure `rustup` + the musl target (or OpenWrt `staging_dir` Cargo) is available on the build host.

---

## 🔗 Related Repositories

- 📦 Unified Package Feed: [crysister/rtl9617c-packages](https://github.com/crysister/rtl9617c-packages/blob/main/README_EN.md)
- 🖥️ Companion LuCI UI: [crysister/luci-app-rtl9617c-pon](https://github.com/crysister/luci-app-rtl9617c-pon/blob/main/README_EN.md)
- 🏠 ImmortalWrt Main Tree: [crysister/rtl9617c-immortalwrt](https://github.com/crysister/rtl9617c-immortalwrt)
- 🌐 OpenWrt Main Tree: [lyq1996/rtl9617c-openwrt](https://github.com/lyq1996/rtl9617c-openwrt)

---

## 📄 License

Licensed under the **GNU General Public License v2.0 (GPL-2.0)** — see [LICENSE](LICENSE) for full details.
