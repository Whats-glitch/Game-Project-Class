# Goalkeeper Pong (C++)

A single-player Pong-style soccer game written in C++17 with a native macOS Cocoa/CoreGraphics renderer. You play as the **Goalkeeper** defending the left goal against an **Enemy Striker** trying to score.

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
- `Esc`: Quit

## Build & Run
```bash
make run
```

## Run Unit Tests
```bash
make test
```
