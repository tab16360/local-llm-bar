<div align="center">

<img src="assets/icon.png" width="96" alt="LocalLLMBar Icon" />

# LocalLLMBar（本地大模型状态栏）

[English](README.md) | **简体中文**

[![License](https://img.shields.io/badge/License-Apache_2.0-blue.svg)](LICENSE)
[![Platform](https://img.shields.io/badge/macOS-13%2B-black.svg)]()
[![Swift](https://img.shields.io/badge/Swift-Native-orange.svg)]()

一个极简、单文件、纯原生 macOS 顶部状态栏工具（Swift + SwiftUI + AppKit + IOKit），用于按需启停本机 [`llama.cpp`](https://github.com/ggml-org/llama.cpp)（`llama-server`）大模型，并实时监控内存、CPU、磁盘 I/O、Token 速度与运行状态，无缝配合 **OpenCode**、**Codex**、**Claude Code** 等客户端使用。

<br />

<img src="assets/screenshot-zh.jpg" width="360" alt="LocalLLMBar 状态栏面板截图（中文）" />

</div>

---

## 核心特性

- **按需启停、用完即释放**：平时仅挂状态栏图标零内存占用；点击停止立即终止 `llama-server` 释放全部统一内存。
- **实时资源监控**：
  - 整机统一内存进度条（原生 Mach `host_statistics64`）
  - `llama-server` 推理进程 RSS 内存与 CPU 占用
  - 实时磁盘读/写速率 `MB/s`（原生 `IOKit`，适合监控 Qwen 4 Engram SSD mmap 读盘与 swap 压力）
- **实时 Token 速度**：实时/最近一轮的生成速度（`tok/s`）与提示词预填充速度（`tok/s`）。
- **可选 LoRA 开关**：支持在面板里一键开关 `--lora` 外挂权重。
- **原生状态栏交互**：固定锚点无边框悬浮面板（无 `NSPopover` 跳动），左键展开/收起，右键弹出快捷菜单，一键拉起 OpenCode 等客户端。
- **极致轻量**：单文件纯 Swift 编写，编译后仅约 `350 KB`，零第三方依赖。

## 环境要求

- macOS 13+（推荐 Apple Silicon）
- Xcode Command Line Tools（提供 `swiftc`）
- [`llama.cpp`](https://github.com/ggml-org/llama.cpp)：`brew install llama.cpp`

## 快速开始

1. **复制并编辑配置文件**：

```zsh
mkdir -p ~/.config/local-llm-bar
cp config.example.json ~/.config/local-llm-bar/config.json
```

打开 `~/.config/local-llm-bar/config.json`，把 `modelPath` 改成你本机的 `.gguf` 模型路径（如果不用 LoRA，把 `loraPath` 设为 `null` 或删除即可）。

2. **一键编译并运行**：

```zsh
./build.sh --run
```

默认打包到 `~/Applications/本地大模型状态栏.app`（也可通过 `APP_DIR=... APP_NAME=LocalLLMBar.app ./build.sh --run` 自定义）。

## 配置说明（`~/.config/local-llm-bar/config.json`）

| 字段 | 说明 | 默认值 |
| :--- | :--- | :--- |
| `llamaServerBin` | 自定义 `llama-server` 路径（`null` 时自动探测 Homebrew） | `null` |
| `modelPath` | 本机 `.gguf` 模型路径（支持 `~`） | — |
| `modelAlias` | 暴露在 `/v1/models` 的模型名 | `"local-llm"` |
| `modelDisplay` | 面板顶部显示的模型名称 | `"Local GGUF Model"` |
| `loraPath` | 可选 `.gguf` LoRA 路径 | `null` |
| `loraLabel` | 面板上 LoRA 开关的显示名称 | `"LoRA"` |
| `host` / `port` | 本地监听地址与端口 | `"127.0.0.1"` / `1234` |
| `contextSize` | 上下文长度（`-c`） | `32768` |
| `kvCacheType` | KV Cache 量化类型（`-ctk` / `-ctv`） | `"q4_0"` |
| `fitTargetMiB` | `-fit on -fitt` 预留内存余量（MiB） | `2048` |
| `clientAppName` | 点击快捷按钮打开的 macOS 客户端名 | `"OpenCode"` |

## 开源协议

本项目基于 [Apache License, Version 2.0](LICENSE) 开源。
