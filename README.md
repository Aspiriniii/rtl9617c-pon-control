<div align="center">

# 📡 rtl9617c-pon-control

**Realtek RTL9617C (Taurus) 原生 PON 认证、OAM / OMCI 协议栈与光链路控制套件**

**简体中文** | [English](README_EN.md)

[![License: GPL-2.0](https://img.shields.io/badge/License-GPL--2.0-blue.svg)](LICENSE)
[![Target: RTL9617C](https://img.shields.io/badge/Target-RTL9617C%20(Taurus)-brightgreen.svg)](https://github.com/crysister/rtl9617c-packages)
[![Protocols: 10G EPON / XG-PON](https://img.shields.io/badge/PON-10G--EPON%20(Asymmetric)%20%7C%20XG--PON-blueviolet.svg)](#核心卖点)
[![OpenWrt / ImmortalWrt](https://img.shields.io/badge/OpenWrt%20%2F%20ImmortalWrt-6.18-orange.svg)](#安装与编译)

*100% 开源原生用户态 PON 控制面：彻底摆脱运营商原厂闭源 `omcid` / `oamd` 二进制，实机支持 10G EPON（非对称）与 XG-PON 光接入。*

</div>

---

## ✨ 核心卖点

- **🔓 彻底去闭源，纯开源原生协议栈**：不依赖 Realtek 闭源 SDK 或运营商专有守护进程，使用 C11 + Rust（静态链接 `librtl9617c_omci.a`）原生实现 EPON OAM 与 ITU-T G.988 OMCI 协议栈。
- **🌐 10G EPON（非对称）与 XG-PON 实机适配**：一套控制面统一驱动 OAM 与 OMCI，按 UCI 配置自动下发 OLT 认证与业务流表（当前适配机型如 PT1500-H10 / H01、TYFZA1 受板载 10G 非对称激光头物理限制，实际支持 **10G EPON 非对称** 与 **XG-PON**；底层软件栈亦保留对其他标准 PON 模式的协议代码支持）。
- **🛡️ 完整运营商身份与安全认证**：内置 `pon-identity` 支持 LOID / Password、ITU-T SN、ONU MAC 及 CTC 扩展鉴权（含 SHA-256 校验），适配电信 / 联通 / 移动等主流 OLT 局端。
- **⚡ 零侵入网口规范化与 LED 联动**：附带 `pon-leds`（`ucode` 轻量化光口/LOS/互联网指示灯联动）与 `89-rtl9617c-lan-ports`（规范 LAN 口命名），极低内存与 CPU 占用。
- **📊 实机可视化生态闭环**：配合 [luci-app-rtl9617c-pon](https://github.com/crysister/luci-app-rtl9617c-pon) 实现全中文 Web 光功率 DDMI 遥测、OAM/OMCI 认证配置与一键诊断。

---

## 🖼️ 实机运行效果（配合 `luci-app-rtl9617c-pon`）

<div align="center">
  <img src="docs/images/pon-status.png" alt="RTL9617C 10G EPON 实时光链路注册与 DDMI 遥测" width="95%" />
  <br />
  <sub>Youhua PT1500-H10 实机 10G EPON（非对称）注册上线、OLT CTC 配置下发与 A2h 光模块 DDMI 实时遥测</sub>
</div>

---

## 🏗️ 架构与组件清单

```mermaid
flowchart LR
    UCI["/etc/config/pon<br/>UCI 统一配置"] --> INIT["/etc/init.d/pon<br/>服务编排"]
    INIT --> ID["pon-identity<br/>SN / MAC / LOID 注入"]
    INIT --> OAMD["pon-oamd (C11)<br/>10G-EPON CTC OAM"]
    INIT --> OMCID["pon-omcid (C11 + Rust)<br/>XG-PON / ITU-T G.988 OMCI"]
    OAMD --> DRV["RTL9617C 内核 PON 驱动<br/>4f5500000.pon"]
    OMCID --> DRV
    ID --> DRV
    DRV --> STATUS["pon-status CLI &<br/>pon-leds.uc 指示灯"]
    DRV --> LUCI["luci-app-rtl9617c-pon<br/>Web 可视化面板"]
```

| 组件 | 路径 | 说明 |
| :--- | :--- | :--- |
| **`pon-oamd`** | `/usr/sbin/pon-oamd` | 10G EPON（非对称）OAM 守护进程，支持中国电信 CTC 扩展发现、LOID/MAC 鉴权与端口 VLAN 业务下发 |
| **`pon-omcid`** | `/usr/sbin/pon-omcid` | XG-PON / ITU-T G.988 OMCI 守护进程，底层集成开源 Rust `omci` 协议库（MIB / Schema / Provisioning） |
| **`pon-identity`** | `/usr/sbin/pon-identity` | 光猫身份配置工具（ONU MAC、PON SN、LOID 与密码校验注入） |
| **`pon-status`** | `/usr/sbin/pon-status` | 命令行光链路状态、注册阶段、BOSA 温度/光功率快速查询工具 |
| **`pon-leds.uc`** | `/usr/share/rtl9617c/pon-leds.uc` | 轻量化 `ucode` 指示灯状态机，实时联动 PON 注册、LOS 失光与拨号灯效 |
| **`89-rtl9617c-lan-ports`** | `/etc/uci-defaults/89-rtl9617c-lan-ports` | 首次开机自动规范物理网口顺序与命名 |
| **`90-rtl9617c-pon-mode`** | `/etc/uci-defaults/90-rtl9617c-pon-mode` | 首次开机按机型修正线路模式（目前仅天邑 TYFCA1：`epon-d10g` → `gpon`，只改一次） |

---

## 🚀 安装与编译

> [!IMPORTANT]
> **主仓库要求**：编译 **OpenWrt** 请务必使用 [**lyq1996/rtl9617c-openwrt**](https://github.com/lyq1996/rtl9617c-openwrt)（`refactor` 分支），编译 **ImmortalWrt** 请使用 [**crysister/rtl9617c-immortalwrt**](https://github.com/crysister/rtl9617c-immortalwrt)（两者均已内置 RTL9617C 内核驱动与 `rtl9617c-packages` 源；原版上游 OpenWrt 尚未包含 `rtl9617c` 平台）。

将统一软件源添加到 OpenWrt / ImmortalWrt 的 `feeds.conf.default`：

```text
src-git rtl9617c https://github.com/crysister/rtl9617c-packages.git
```

更新并安装软件包：

```sh
./scripts/feeds update rtl9617c
./scripts/feeds install -a -p rtl9617c
```

在 `make menuconfig` 中勾选：
- `Network → rtl9617c-pon-control`
- （推荐配套）`LuCI → Applications → luci-app-rtl9617c-pon`

> **编译依赖提示**：`pon-omcid` 使用 Rust 交叉编译（默认 `aarch64-unknown-linux-musl`），构建机需安装 `rustup` 及对应 target，或使用 OpenWrt `staging_dir` 内置 Cargo。

---

## 🔗 关联仓库

- 📦 统一软件源集合：[crysister/rtl9617c-packages](https://github.com/crysister/rtl9617c-packages)
- 🖥️ 配套 Web 管理界面：[crysister/luci-app-rtl9617c-pon](https://github.com/crysister/luci-app-rtl9617c-pon)
- 🏠 ImmortalWrt 主仓库：[crysister/rtl9617c-immortalwrt](https://github.com/crysister/rtl9617c-immortalwrt)
- 🌐 OpenWrt 主仓库：[lyq1996/rtl9617c-openwrt](https://github.com/lyq1996/rtl9617c-openwrt)

---

## 📄 开源协议

本项目基于 **GNU General Public License v2.0** 协议开源，详见 [LICENSE](LICENSE)。
