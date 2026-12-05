<div align="center">

<img src="assets/icon.png" width="96" alt="LocalLLMBar Icon" />

# LocalLLMBar

**English** | [简体中文](README.zh-CN.md)

[![License](https://img.shields.io/badge/License-Apache_2.0-blue.svg)](LICENSE)
[![Platform](https://img.shields.io/badge/macOS-13%2B-black.svg)]()
[![Swift](https://img.shields.io/badge/Swift-Native-orange.svg)]()

A lightweight, single-file native macOS menu bar app (Swift + SwiftUI + AppKit + IOKit) for starting, stopping, and monitoring local [`llama.cpp`](https://github.com/ggml-org/llama.cpp) (`llama-server`) models on demand — built for seamless use with coding harnesses like **OpenCode**, **Codex**, and **Claude Code**.

<br />

<img src="assets/screenshot-en.jpg" width="360" alt="LocalLLMBar Menu Bar Panel Screenshot (English)" />

</div>

---

## Features

- **On-Demand Start & Stop**: Zero background RAM when stopped; stopping immediately frees all unified memory.
- **Live Resource Monitor**:
  - System Unified Memory progress bar (native Mach `host_statistics64`)
  - `llama-server` process RSS memory & CPU usage
  - Real-time Disk Read/Write I/O in `MB/s` via native `IOKit` (ideal for watching SSD mmap / Engram offloading & swap pressure)
- **Live Token Speed**: Real-time & last-turn generation speed (`tok/s`) and prompt prefill speed (`tok/s`).
- **Optional LoRA Toggle**: Dynamically enable/disable a `--lora` adapter right from the menu bar panel.
- **Native macOS UX**: Fixed-anchor borderless floating panel (no `NSPopover` jitter), left-click toggle, right-click quick menu, one-click client launch (e.g., OpenCode).
- **Tiny Footprint**: Single-file pure Swift, compiles to a ~350 KB native binary with zero third-party dependencies.

## Requirements

- macOS 13+ (Apple Silicon recommended)
- Xcode Command Line Tools (`swiftc`)
- [`llama.cpp`](https://github.com/ggml-org/llama.cpp): `brew install llama.cpp`

## Quick Start

1. **Copy the example config**:

```zsh
mkdir -p ~/.config/local-llm-bar
cp config.example.json ~/.config/local-llm-bar/config.json
```

Edit `~/.config/local-llm-bar/config.json` and set `modelPath` to your local `.gguf` file (`loraPath` is optional — omit or set `null` if unused).

2. **Build & Run**:

```zsh
./build.sh --run
```

By default, the app bundle is installed to `~/Applications/本地大模型状态栏.app` (customize with `APP_DIR=... APP_NAME=LocalLLMBar.app ./build.sh --run`).

## Configuration (`~/.config/local-llm-bar/config.json`)

| Key | Description | Default |
| :--- | :--- | :--- |
| `llamaServerBin` | Custom `llama-server` binary path (`null` auto-detects Homebrew) | `null` |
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

## License

Licensed under the [Apache License, Version 2.0](LICENSE).
