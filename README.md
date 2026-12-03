# Goalkeeper Pong (C++)

A single-player Pong-style soccer game written in C++17. You play as the **Goalkeeper** defending the left goal against an **Enemy Striker** trying to score.

## Play in Browser (GitHub Pages)
Once GitHub Pages is enabled (**Settings → Pages → Source: GitHub Actions**), play directly in your browser without downloading anything:
- **[Play Goalkeeper Pong Online](https://whats-glitch.github.io/Game-Project-Class/)**

*(GitHub Actions compiles [game.cpp](src/game.cpp) and [web_bridge.cpp](src/web_bridge.cpp) into WebAssembly using Emscripten and hosts [web/index.html](web/index.html).)*

## Features
- **Goalkeeper vs. Enemy Striker**: Defend the left goal mouth while deflecting shots back down the pitch. Clear a shot past the striker into their net for a **Counter Goal**!
- **Dive Boost & Stamina**: Hold `Shift` while moving for a quick goalkeeper dive boost.
- **Dynamic Shots & Power Volleys**: Deflection angle depends on where you meet the ball, and every 3rd rally hit triggers a faster striker power shot.
- **Three Difficulty Levels**: Switch anytime between **Amateur** (`1`), **Pro** (`2`), and **World Class** (`3`).
- **Save & Streak Tracking**: Tracks total saves, active save streak, and best streak alongside the first-to-5 match score.

## Controls
- `W` / `S` or `↑` / `↓`: Move Goalkeeper up/down
- `Shift` (hold while moving): Quick Dive Boost
- `Space` or `Enter`: Kick off / Pause / Resume / Play Again
- `P`: Pause / Resume
- `R`: Restart match
- `1`, `2`, `3`: Amateur / Pro / World Class difficulty
- `Esc` (macOS app): Quit

## Build & Run Locally (macOS)
```bash
make run
```

## Run Unit Tests
```bash
make test
```
