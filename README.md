# LocalLLMBar

[![License](https://img.shields.io/badge/License-Apache_2.0-blue.svg)](LICENSE)
[![Platform](https://img.shields.io/badge/macOS-13%2B-black.svg)]()
[![Swift](https://img.shields.io/badge/Swift-Native-orange.svg)]()

A lightweight, single-file native macOS menu bar app (Swift + SwiftUI + AppKit + IOKit) for starting, stopping, and monitoring local [`llama.cpp`](https://github.com/ggml-org/llama.cpp) (`llama-server`) models on demand — built for seamless use with coding harnesses like **OpenCode**, **Codex**, and **Claude Code**.

一个极简、单文件、纯原生 macOS 顶部状态栏工具（Swift + SwiftUI + IOKit），用于按需启停本机 `llama-server` 大模型，并实时监控内存、CPU、磁盘 I/O、Token 速度与运行状态。

## Features / 核心特性

- **On-Demand Start & Stop / 按需启停**：Zero background RAM when stopped; stopping immediately frees all unified memory.
- **Live Resource Monitor / 实时资源监控**：
  - System Unified Memory bar (Mach `host_statistics64`)
  - `llama-server` RSS memory & CPU usage
  - Real-time Disk Read/Write I/O in `MB/s` via native `IOKit` (great for monitoring SSD mmap / Engram offloading & swap)
- **Live Token Speed / 实时 Token 速度**：Live & last-turn generation (`tok/s`) and prompt prefill speed (`tok/s`).
- **Optional LoRA Switch / 可选 LoRA 开关**：Dynamically toggle a `--lora` adapter (e.g., uncensored/task LoRA) directly in the panel.
- **Native Menu Bar UX / 原生交互**：Fixed-anchor borderless floating panel (no `NSPopover` jitter), left-click toggle, right-click quick menu, one-click client launch (e.g., OpenCode).
- **Tiny Footprint / 极致轻量**：Compiles to a ~350 KB native arm64/x86_64 binary with zero third-party dependencies.

## Requirements / 环境要求

- macOS 13+ (Apple Silicon recommended)
- Xcode Command Line Tools (`swiftc`)
- [`llama.cpp`](https://github.com/ggml-org/llama.cpp): `brew install llama.cpp`

## Quick Start / 快速开始

1. **Copy the example config / 复制配置模板**：

```zsh
mkdir -p ~/.config/local-llm-bar
cp config.example.json ~/.config/local-llm-bar/config.json
```

Edit `~/.config/local-llm-bar/config.json` and point `modelPath` to your local `.gguf` file (`loraPath` is optional — omit or set `null` if unused).

2. **Build & Run / 编译并运行**：

```zsh
./build.sh --run
```

By default, the app bundle is built to `~/Applications/本地大模型状态栏.app` (customize via `APP_DIR=... APP_NAME=LocalLLMBar.app ./build.sh --run`).

## Configuration / 配置说明 (`~/.config/local-llm-bar/config.json`)

| Key | Description | Default |
| :--- | :--- | :--- |
| `llamaServerBin` | Custom `llama-server` path (`null` auto-detects Homebrew) | `null` |
| `modelPath` | Path to local `.gguf` model (supports `~`) | — |
| `modelAlias` | Model ID exposed on `/v1/models` | `"local-llm"` |
| `modelDisplay` | Display title in the panel header | `"Local GGUF Model"` |
| `loraPath` | Optional `.gguf` LoRA adapter path | `null` |
| `loraLabel` | Label for the LoRA switch in the UI | `"LoRA"` |
| `host` / `port` | Local bind host & port | `"127.0.0.1"` / `1234` |
| `contextSize` | Context window (`-c`) | `32768` |
| `kvCacheType` | KV cache quantization (`-ctk` / `-ctv`) | `"q4_0"` |
| `fitTargetMiB` | Memory margin for `-fit on -fitt` | `2048` |
| `clientAppName` | macOS app opened by the quick-launch button | `"OpenCode"` |

## License / 开源协议

Licensed under the [Apache License, Version 2.0](LICENSE).
