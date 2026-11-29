# Catch the Apple (16-bit x86 NASM)

A 16-bit real-mode text-mode game written in **NASM** assembly (`[org 0x0100]`) for **DOSBox**, rendering directly to `0xB800` video memory.

## Gameplay Demo

https://github.com/user-attachments/assets/f64a2b28-b1f7-4eb1-8ede-b21e325a6dc5


## Gameplay & Scoring
- **Green Apple:** +5 points
- **Red Apple:** +10 points
- **Golden Apple:** +15 points
- **Rotten Apple:** Game over
- **Time Limit:** 2 minutes (tracked via BIOS timer ticks `INT 0x1A`)

## Controls
- **Left / Right Arrow:** Move basket
- **Enter:** Start / Continue / Play again
- **Esc:** Quit

## Build & Run (DOSBox + NASM)
1. Open **DOSBox** and mount your project folder:
   ```dos
   mount c D:\path\to\project
   c:
   ```
2. Assemble `game.asm` using NASM:
   ```dos
   nasm game.asm -o game.com -l game.lst
   ```
3. Run the game (or open it in AFD debugger):
   ```dos
   game.com
   ```
