; ============================
;       CATCH THE APPLE
; ============================
[org 0x0100]

; ---------------- settings ----------------
; equ basically serves the purpose of constant, it replaces NUMOBJ with 4 everywhere in the code in assembly time
PHASE1     equ 0            ; 1 = Phase I demo (static screen), 0 = full game (Phase II)

TOTALTICKS equ 2184         ; 2 minutes = 120 s * 18.2 ticks
NUMOBJ     equ 4            ; number of falling objects - game maintains 4 falling objs at a time
PLAYERROW  equ 22           ; top row of the basket (it uses rows 22,23,24)
MAXCOL     equ 77           ; last column where a 3-wide object still fits (77 + 3 = 80)
STEP       equ 2            ; horizantal movement of basket => columns moved per key press (left/ rigth arrow key)
FALLDELAY  equ 3            ; vertical movement of objects => objects fall one row every 3 frames (bigger = slower)
                            ; fall speed of apples basically
							; one frame takes 1/18.2 s => apples move 18.2/3 = 6.07 rows per second -- logic in gameloop subrotuine

; ---------------- macros (just to keep the code short) ----------------
; we re using macros here to avoid rewritng the same instruction again and again
; %macro tells NASM that we re defining a macro
; PRINT is the name of macro
; 4 tells that this macro accepts 4 parameters
; %1 = adress of string
; %2 = row where we want to print
; %3 = col where we want to print
; %4 = colour attribute
; e.g: PRINT strtitle, 1, 29, 0x0A
%macro PRINT 4                      ; PRINT string, row, col, attribute
    mov si, %1                      ; string address
    mov di, (%2 * 80 + %3) * 2      ; calculates video mem offset where we want to print
    mov ah, %4
    call printstr                   ; subroutine
	; si = address of string
	; di = video memory offset  (ES:DI -> exact screen location, ES already contains B800)
	; ah = colour attribute
%endmacro

%macro DRAW 3   ; DRAW shape, row, col
    mov si, %1  ; shape = si
    mov ax, %2  ; row = ax
    mov bx, %3  ; col = bx
    call draw3x3
%endmacro

; ============================================================
;                         MAIN PROGRAM
; ============================================================
start:
    mov ax, 0xB800          ; text-mode video memory segment
    mov es, ax              ; ES stays = B800 for the whole program
    cld

mainloop:
    call startscreen        ; title + legend, waits for Enter
%if PHASE1 == 1
    call phase1screen       ; static game screen (Phase I)
%else
    call initgame           ; reset score, timer, objects
    call gameloop           ; play until time is up or rotten apple is caught
%endif                      ; end of conditional block
    call endscreen          ; final score, Enter = play again, Esc = quit
    jmp mainloop

exitprog:
    call clearscreen
    mov ax, 0x4C00          ; terminate program
    int 0x21

; ============================================================
;                    BASIC SCREEN ROUTINES
; ============================================================

; ---- clearscreen : fills the whole screen with blank cells ----
clearscreen:
    pusha
    cld
    xor di, di
    mov ax, 0x0720          ; space, light grey on black
    mov cx, 2000            ; 80*25 cells
    rep stosw
    popa
    ret

; ---- draw3x3 : draws one 3x3 shape
;
draw3x3:
    ; AX = row
	; BX = column
	; SI = address of the 9 words of the shape
    ; DS:SI => source of shape
	; ES:DI => destination in video memory
    pusha
    cld  ; we need to move forward in memory => inc si and di by 2
	; --------- Calcualting Starting Screen Position --------------
    mov di, 80
    mul di                  ; AX = row * 80, AX already contains row number
    add ax, bx              ; + column
    shl ax, 1               ; * 2 bytes per cell
    mov di, ax              ; DI = starting offset in video memory
    mov cx, 3               ; 3 rows
d3_row:
    push di                 ; preserving starting offset of shape so that drawing takes place properly -- bcs di moves 6 bytes forward after copying 3 words -- we want printin gof shape to tak place right below it and not 6 bytes after
    movsw                   ; copy one cell (char + attribute) DS:SI ---> ES:DI
    movsw                   ; we write movs instruction 3 times bcz our shape occupies 3 cols
    movsw
    pop di
    add di, 160             ; go to next screen row -- 1 row = 160 bytes (80 * 2)
    loop d3_row
    popa
    ret

; ---- printstr : prints a 0-terminated string
; doesn't receive row and col directly but the calculated video memory offset in DI -- called by macro btw
; SI = string, DI = screen offset, AH = attribute, DS = CS (by default bcs we know initially CS = DS = ES = SS) but we explicitly did ES = B800 so yea
printstr:
    push ax
    push si
    push di
    cld
ps_next:
    lodsb             ; AL = next character --> loads one byte from DS:SI into AL -- DS points to CS by default bcs initially CS = DS = ES = SS
    cmp al, 0         ; 0 = end of string
    je ps_done
    stosw             ; AH (attribute) : AL (char) -> screen --> stores AX at ES:DI
    jmp ps_next
ps_done:
    pop di
    pop si
    pop ax
    ret

; ---- printnum : prints an unsigned number
; AX = number, DI = screen offset, BL = attribute
printnum:
    pusha
    cld
    mov cx, 0               ; counts how many digits no. has
    mov si, 10              ; divisor -- we ll be dividing by 10 repeatedly
pn_div:
    ; unsigned word division: AX = quotient, DX = remainder
	; clearing DX bcs we only want to divide AX by SI. however, word div by default does DX:AX/SI so setting DX = 0
    xor dx, dx
    div si                  ; AX = AX / 10, DX = remainder (a digit)
    push dx                 ; dx = last dig -- digits come out backwards, so push them
    inc cx
    cmp ax, 0               ; continue till quotient = 0
    jne pn_div
    mov ah, bl              ; attribute
pn_print:
    pop dx                  ; now they come out in the right order
    add dl, '0'             ; equivalent to adding 30h to gwt correct ASCII
    mov al, dl
    stosw
    loop pn_print           ; cx contains number of digits
    popa
    ret

; ---- waitenter : waits for Enter (returns) or Esc (exits program)
waitenter:
    push ax                 ; pushign ax because procedure will modify AH and AL while reading keyboard
we_loop:
    ; wait until a key is pressed, read that key, AL = ASCII, AH = scan code
    mov ah, 0
    int 0x16                ; key board interrupt
    cmp al, 13              ; Enter ? --> 13 is ASCII for enter
    je we_done
    cmp al, 27              ; Esc ? --> 27 is ASCII for escape
    jne we_loop             ; ignore if the key is neither enter nor escape and wait for another keystroke
    jmp exitprog            ; exit if escape was pressed
we_done:
    pop ax
    ret

; ---- flushkeys : clears all pending keyboard inputs from buffer
; say the user presses some key when the program is not meant to be reading inputs
; and when it IS meant to read inputs, it might read the ones in buffer (garbage) so we d wan tto have those cleared right
flushkeys:
    push ax
fk_loop:
    mov ah, 1               ; check whether a key is waiting in buffer
    int 0x16                ; ZF = 1 if no key waiting -- ZF = 0 key is waiting
    jz fk_done              ; ZF = 1 => no key waiting => stop flushing
    mov ah, 0
    int 0x16                ; read and discard
    jmp fk_loop
fk_done:
    pop ax
    ret

; ============================================================
;                        START SCREEN
; ============================================================
startscreen:
    ; ----------- INTRODUCTORY SCREEN -------------
	; 1. clears the screen
	; 2. display gae title and subtitle
	; 3. show al objects and their description
	; 4. display duration and controls
	; 5. wait for 'enter' or 'escape'

    call clearscreen

	; PRINT string, row, column, attribute
    PRINT strtitle, 1, 29, 0x0A
    PRINT strsub, 3, 24, 0x0B

	;DRAW shape, row, column
    DRAW greenapple, 6, 24
    PRINT strgreen, 7, 29, 0x0A
    DRAW redapple, 9, 24
    PRINT strred, 10, 29, 0x0C
    DRAW goldapple, 12, 24
    PRINT strgold, 13, 29, 0x0E
    DRAW rotten, 15, 24
    PRINT strrottinfo, 16, 29, 0x08
    DRAW basket, 18, 24
    PRINT strbasket, 19, 29, 0x06

	; PRINT string, row, column, attribute
    PRINT strtwomin, 21, 17, 0x0B
    PRINT strenter, 22, 30, 0x0F
    PRINT stresc, 23, 31, 0x08
	; wait for enter (or escape)
    call waitenter
    ret

; ============================================================
;                          END SCREEN
; ============================================================
endscreen:
    ; displays final screen when the game ends
	; tell whether the player lost to: rotten apple, time out
	; gives option to replay

    ; wy flush keys first?
	; when the game ends, their might be values in buffer (left, right arrow keys etc)
	; we d want to clear them to not affect end screen's input handling

    call flushkeys
    call clearscreen

	; PRINT string, row, column, attribute
    PRINT strgameover, 5, 31, 0x0C
	; gameover == 1 =>rotten apple was caught
	; gameover == 0 => time ran out
    cmp word [gameover], 1
    je es_rotten
    PRINT strtimeup, 8, 34, 0x0E
    jmp es_score
es_rotten:
    PRINT strrotthit, 8, 27, 0x0E
es_score:
    PRINT strfinal, 11, 33, 0x0A
    mov ax, [score]
    mov di, (11 * 80 + 46) * 2        ; calculate screen position DI = (row*80 + col)*2
    mov bl, 0x0A                      ; sets colour attribute for printnum -- later in print num it does mov ah, bl
    call printnum
    PRINT strreplay, 15, 20, 0x07
    call waitenter
    ret

; ============================================================
;                  PHASE I : STATIC GAME SCREEN
; ============================================================
phase1screen:
    call initgame                   ; set game to default values
    ; one object of every kind, side by side -- index inc by 2 bcs we defined each element as word
    mov word [objtype+0], 0         ; green apple
    mov word [objtype+2], 1         ; red apple
    mov word [objtype+4], 2         ; golden apple
    mov word [objtype+6], 3         ; rotten apple
    ; lining objects horizontally -- each 16 cols apart
    mov word [objcol+0], 12         ; place object 0 at column 12
    mov word [objcol+2], 28
    mov word [objcol+4], 44
    mov word [objcol+6], 60
    ; on the same row -- for phase one we want them in same line 8 -- lined agaist one anothher
    mov word [objrow+0], 8
    mov word [objrow+2], 8
    mov word [objrow+4], 8
    mov word [objrow+6], 8
    ; drawing everything at once
    call clearscreen
    call drawhudbar                 ; draws the blue top header bar ("APPLE CATCH").
    call drawobjects                ; Looks at the manual positions and types we just set up and draws all four 3x3 apples onto the screen at once
    call drawplayer                 ; Draws the player's basket at its default position.
    call drawhud                    ; Draws the timer and score on the top bar.
    call waitenter                  ; Enter -> end screen
    ret

; ============================================================
;                       GAME (PHASE II)
; ============================================================

; ---- initgame : resets everything for a new game ----
initgame:
    pusha
    mov word [score], 0
    mov word [playercol], 38 ; basket starts at column 38
    mov word [fallcount], 0  ; the counter responsible for controlling apple movement is reset.
    mov word [gameover], 0
	; -----------TIMER INTERRUPT--------------
	; this particular service gets the current timer tick count since midnight
	; CX:DX = no. of ticks since midnight -- CX -> higher bits, DX -> lower bits
	; for our gam we only need DX bcs we need ot know how much time has passed since the game started
	; AL == 0 if midnight hasnot passsed since last read
	; AL != 0 if midnight has passed since last read
    mov ah, 0
    int 0x1A                ; CX:DX = no. of ticks since midnight
    mov [starttick], dx     ; remember when the game started
    mov [lasttick], dx
    mov [seed], dx          ; provides initial value for random number generator
    ; -- used by random subroutine to generate different apple columns and types
    mov si, 0               ; being used as index (in bytes) into the object arrays
    mov cx, NUMOBJ          ; NUMOBJ = 4 = no. of apples to show at a time
    mov ax, 1               ; stores the starting row of the first apple
	; will increment by 5 in each iteration ****
	; why? so all four apples dont start at exactly the same vertical position in the beginning
	; why tho? bcs when the game first starts and all apples are in the same row, it'd mean that they'll reach botton all at once
	; making it impossible to catch them all together
	; this is only for the start of game after the first apple falls, the next one falls independently of others
ig_loop:
    call resetobject        ; generate a random column and type and stores them into objcol and objtype (uses si to know which obj its currently initialising)
    mov [objrow+si], ax     ; stagger the start rows: 1, 6, 11, 16 -- remember we were supposed to add 5 in each iteration? ****
    add ax, 5
    add si, 2
    loop ig_loop
    popa
    ret

; ---- gameloop : one pass of the loop = one frame (about 1/18 s) ----
; runs the actual apple catch game
; gl_frame represents one frame of gameplay
; 1. waits for the next clock tick
; 2. time limit (2 min) exceeded?
; 3. erase objs from their old positions
; 4. reads player's keyboard input
; 5. moves apples when supp to be moved
; 6. apple caught in basket?
; 7. draws at updated Position
; 8. repeat


; NOTE: gameloop runs 18 times per second bcs it waits for next tick
; why?
; without waittick loop woul dexecute as fast as the processor could run it
; making it way too fast and thus impossible to play
; cmp word [fallcount], FALLDELAY --> SPEED CONTROL FOR APPLES
; one frame takes 1/18.2 s => apples move 18.2/3 = 6.07 rows per second

gameloop:
    call clearscreen
    call drawhudbar
gl_frame:     ; represents one frame of gameplay
    call waittick           ; wait for the next clock tick
    mov ax, [lasttick]      ; most recent registered tick -- since waittick waited for a new tick, lasttick has been updated
    sub ax, [starttick]     ; ticks since game start
    cmp ax, TOTALTICKS
    jae gl_end              ; 2 minutes over
    call eraseobjects       ; erase everything at its old position
    call eraseplayer
    call readkeys           ; left / right arrows
    inc word [fallcount]
    cmp word [fallcount], FALLDELAY ; we dont want apples to move down on every frame but once evrey three frames
    jb gl_nomove            ; fallcount< FALLDELAY(3)? jump to gl_nomove (skip apple movement): reset fall count & move apples down by one row
    mov word [fallcount], 0
    call moveobjects        ; objects fall one row
gl_nomove:
    call checkcollisions
	; normal apple caught --> increase score & reset that apple
	; rotten apple caught --> set gameover = 1
    cmp word [gameover], 1
    je gl_end               ; rotten apple caught
    call drawobjects        ; draw everything at the new position
    call drawplayer
    call drawhud
    jmp gl_frame
gl_end:
    ret

; ---- waittick : waits until the BIOS clock tick changes ----
; gameloop calls waittick at the beginning of every frame
waittick:
    push ax
    push cx
    push dx
wt_again:
    mov ah, 0
    int 0x1A
	; gets the current timer tick count since midnight
	; CX:DX = no. of ticks since midnight -- CX -> higher bits, DX -> lower bits
    cmp dx, [lasttick]  ; we compare the current tick with the last tick
    je wt_again  ; if lasttick == current tick(DX) --> continue waiting
    mov [lasttick], dx ; otherwise update lasttick and return
    pop dx
    pop cx
    pop ax
    ret

; ---- READ KEYS : handles all waiting key presses (arrows, Esc) ----
; NOTE: we dont want our game to stop even when the player does nothing
; so we combime both int 0x16 functions i.e. AH = 1 (NON BLOCKING) & AH = 0 (BLOCKING) inside the loop
readkeys:
    pusha
rk_loop:
    mov ah, 1               ; get keyboard buffer state
    int 0x16                ; BIOS keyboard service. any key waiting in buffer? (NON-BLOCKING interrupt)
	; ZF = 1 => no key available in keyboard buffer
	; ZF = 0 => key waiting in keybaord buffer => AH = scancode, AL = ASCII char (NOTE: they key is not removed from the buffer)
    jz rk_done              ; if ZF = 1 => no key waiting? just exit the routine so that the rest of hte game can continue
	; however, if ZF = 0 => key is waiting then mov AH, 0 bcz AH = 1 only peeks at the buffer and doesnt remove it
	; and thus we must mov AH, 0 so that it pulls the value from the buffer and load its scan code into AH
	; here, it wont stop the code bcs previously AH = 1 already confirmed the key is waiting
    mov ah, 0               ; read keystroke
    int 0x16                ; AH = scan code
	; AH = SCAN CODE & AL = ASCII CHAR
    cmp ah, 0x4B            ; left arrow
    je rk_left
    cmp ah, 0x4D            ; right arrow
    je rk_right
    cmp ah, 0x01            ; Esc
    jne rk_loop             ; random key press? loop again
    jmp exitprog            ; Esc was pressed? exit game
rk_left:
    mov ax, [playercol]
    sub ax, STEP            ; STEP = 2
    jge rk_setl             ; still >= 0 (left most col is zero)
    mov ax, 0               ; stop at the left wall, if result is negative (passed the left boundary) set player pos to 0
rk_setl:
    mov [playercol], ax     ; update player col and loop again
    jmp rk_loop
rk_right:
    mov ax, [playercol]
    add ax, STEP
    cmp ax, MAXCOL          ; MAXCOL = 77, rightmost wall
    jbe rk_setr             ; if still hasnt reached the right wall, update pos and loop again
    mov ax, MAXCOL          ; stop at the right wall =>result exceeded the maxcol
rk_setr:
    mov [playercol], ax
    jmp rk_loop
rk_done:
    popa
    ret

; ---- random in: BX = range(upper limit), out AX = random number 0 .. BX-1 (possible output in AX)----
; generates random values that game uses when placing apples
; called by resetobject twice
; 1. generate a random column bw 0 and 77
; 2. generate a random no. bw 0 and 7 to decide apply type
; in: BX = range(upper limit), out AX = random number 0 .. BX-1 (possibl output in AX)
; uses Linear Congruential Generator (LCG) to generate pseudo-random no.s
; seed(new0 = (seed(old)*25173 + 13849)mod 65536
; pseudo-random => look random but are mathematically generated
random:
    push dx                 ; used for mul & div
    mov ax, [seed]          ; variable declared in data section
    mov dx, 25173
    mul dx                  ; seed = seed * 25173, DX = upper 16 bits, AX = lower 16 bits (only lower bits are needed for new seed)
    add ax, 13849           ; + 13849
    mov [seed], ax          ; AX --> new seed
    shr ax, 3               ; low bits are not very random, drop them
    xor dx, dx              ; why? bcs next instruction is div BX => DX:AX/ BX
    div bx                  ; DX = remainder (0 - BX - 1) (BX contains the upper limit)
    mov ax, dx
    pop dx
    ret

; ---- resetobject : object number SI/2 goes back to the top
;      with a new random column and a new random type
resetobject: ;AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
    pusha
    mov word [objrow+si], 1 ; row is always set to one bcs obj must fall from the top
    mov bx, MAXCOL          ; MAXCOL = 77 -- we are supposed to pass upper limit in BX for random to work
    inc bx                  ; 78 possible columns (0..77)
    call random
    mov [objcol+si], ax     ; column is randomly genrerated and assigned
    mov bx, 8               ; uuper limit in bx for random subroutine
    call random             ; 0..7
    mov di, ax
    mov al, [typetab+di]    ; table decides the object type
    mov ah, 0
    mov [objtype+si], ax
    popa
    ret

; ---- moveobjects : every object falls one row ----
; called once every 3 frames (remember the gameloop we had? it calls moveobject once every 3 frames)
moveobjects: ;
    pusha
    mov cx, NUMOBJ  ; NUMOBJ = 4
    mov si, 0
mo_loop:
    inc word [objrow+si] ; every iteration increases the row number by 1
    cmp word [objrow+si], PLAYERROW  ; PLAYERROW = 22 (top row of the basket -- it occupies row 22, 23, 24)
    jbe mo_next  ; row<= 22? continue falling (loop again): reset object - send it back to top (fell past bottom)
    call resetobject        ; fell off the bottom
mo_next:
    add si, 2
    loop mo_loop
    popa
    ret

; ---- checkcollisions : basket vs every object ----
; apple reached basket level?
; apple horizontally aligned w basket?
checkcollisions:
    pusha
    mov cx, NUMOBJ
    mov si, 0
cc_loop:
    mov ax, [objrow+si]
    cmp ax, PLAYERROW - 2   ; cmp AX, 20 -- object not low enough to touch the basket
	; apple is 3 chars tall
	; basket starts at row 22 (22, 23, 24)
    jb cc_next              ; if apples row is below 20, check the next apple
	; check horizontal alignment
    mov ax, [objcol+si]
    sub ax, [playercol]     ; applecol - basketcol if difference is bw -2 and +2 --> overlap --> collision
    cmp ax, -2
    jl cc_next              ; too far left -- skip it
    cmp ax, 2
    jg cc_next              ; too far right -> skip it
	; within range? get apple type
    mov bx, [objtype+si]    ; retrieve type => rotten apple? end game : retrieve points
    cmp bx, 3
    je cc_rotten
    shl bx, 1               ; word table -> index * 2
    mov ax, [points+bx]     ; points+0 = 5, point+2 = 10, points+4 = 15, points+6 = 0
    add [score], ax         ; add 5 / 10 / 15 - add to live score
    call resetobject        ; collected: new object at the top
    jmp cc_next
cc_rotten:
    mov word [gameover], 1
cc_next:
    add si, 2
    loop cc_loop
    popa
    ret

; ---- drawobjects / eraseobjects ----
; draws all kinds of objects at once -- we dont have to call it individually for each apple
drawobjects:
    pusha
    mov cx, NUMOBJ   ; NUMOBJ = 4
    mov si, 0
do_loop:
    mov ax, [objrow+si]
    mov bx, [objcol+si]
    mov di, [objtype+si]
    shl di, 1               ; multiplying by 2 to reach valid offset since we defined using word
    push si
    mov si, [shapetab+di]   ; address of this object's shape: greenapple, redapple, goldapple, rotten
    call draw3x3            ; retrieve the address of shape and draw it
    pop si
    add si, 2               ; every obj is a word not byte hence add 2
    loop do_loop
    popa
    ret

eraseobjects:
    pusha
    mov cx, NUMOBJ
    mov si, 0
eo_loop:
    mov ax, [objrow+si]
    mov bx, [objcol+si]
    push si
    mov si, blank       ; blank == 3*3 empty shape
    call draw3x3
    pop si
    add si, 2
    loop eo_loop
    popa
    ret

; ---- drawplayer / eraseplayer ----
drawplayer:
    pusha
    mov ax, PLAYERROW     ; PLAYERROW = 22
    mov bx, [playercol]   ; initially it is 38 tho it ll change during program
    mov si, basket
    call draw3x3
    popa
    ret

eraseplayer:
    pusha
    mov ax, PLAYERROW ; KKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKK
    mov bx, [playercol]
    mov si, blank
    call draw3x3
    popa
    ret

; ---- getseconds : out AX = seconds left
; seconds = (TOTALTICKS - elapsed) * 10 / 182   (18.2 ticks per second)
; 18.2 ticks = 1 second
; TOTALTICKS = 2184 (18.2 * 120)
; lasttick = BIOS tick count when the game started
; lasttick = most recently observed BIOS tick count
getseconds:
    push bx
    push dx
    mov ax, [lasttick]
    sub ax, [starttick]     ; elapsed ticks => AX = lasttick - starttick
    cmp ax, TOTALTICKS      ; AX >= TOTALTICKS? gameover. jmp to gs_zero
    jae gs_zero
    mov bx, TOTALTICKS
    sub bx, ax              ; remaining ticks (bx) = 2184 - elapsedticks(AX)
	; converting remaining BIOS ticks into seconds
    mov ax, bx              ; now AX = remaining ticks
    mov bx, 10
	; multiplying remaining ticks by 10.
	; why tho?
    ; bcs we know [seconds = remaining ticks/ 18.2]. but we don want to deal with decimal divisor in assembly
	; but since we re v smart we do [seconds = rem. ticks * 10 / 182] ;)
    mul bx                  ; remaining * 10
    mov bx, 182
    div bx                  ; / 182
    jmp gs_done
gs_zero:
    mov ax, 0    ; AX is supposed to contain remaining seconds, if game time is zero, zero seconds remain

gs_done:         ; this label is reached whether the time has expired or not
    pop dx
    pop bx
    ret

; ---- drawhudbar : blue bar on row 0 with the game name ----
; draws blue horizontal bar at the very top of our game and prints game title on it
drawhudbar:
    pusha
    cld
    xor di, di
    mov ax, 0x1F20          ; white on blue, space
    mov cx, 80
    rep stosw
    PRINT strhudtitle, 0, 34, 0x1F
    popa
    ret

; ---- drawhud : timer (top-left) and live score (top-right) ----
drawhud:
    pusha
    PRINT strtimelbl, 0, 2, 0x1F  ; displays timer label
    call getseconds               ; uses it to calculate remaining time
    mov di, (0 * 80 + 8) * 2      ; row = 0, col = 8 --> DI = (row*80 + col)*2 --> top left
    mov bl, 0x1F
    call printnum
    PRINT strscorelbl, 0, 66, 0x1F
    mov ax, [score]
    mov di, (0 * 80 + 73) * 2    ; row = 0, col = 73 --> DI = (row*80 + col)*2 --> top right
    mov bl, 0x1F
    call printnum
    popa
    ret

; ============================================================
;                            DATA
; ============================================================
; every shape = 9 words : high byte = colour, low byte = character

greenapple: dw 0x0720, 0x067C, 0x0A2F          ; green apple  (5)   stem + leaf
            dw 0x0ADB, 0x0ADB, 0x0ADB
            dw 0x0ADF, 0x0ADF, 0x0ADF

redapple:   dw 0x0720, 0x067C, 0x0A2F          ; red apple    (10)
            dw 0x0CDB, 0x0CDB, 0x0CDB
            dw 0x0CDF, 0x0CDF, 0x0CDF

goldapple:  dw 0x0720, 0x067C, 0x0A2F          ; golden apple (15)  with a sparkle
            dw 0x0EDB, 0x0E0F, 0x0EDB
            dw 0x0EDF, 0x0EDF, 0x0EDF

rotten:     dw 0x0720, 0x067C, 0x0A7E          ; rotten apple (game over)  grey, X mark, green worm
            dw 0x08DB, 0x4F58, 0x08DB
            dw 0x08DF, 0x08DF, 0x08DF

basket:     dw 0x065C, 0x0620, 0x062F          ; player basket (woven look)
            dw 0x06B1, 0x06B1, 0x06B1
            dw 0x06DF, 0x06DF, 0x06DF

blank:      times 9 dw 0x0720                  ; used to erase a 3x3 area

shapetab:   dw greenapple, redapple, goldapple, rotten ; type 0..3 -> shape
points:     dw 5, 10, 15, 0                    ; type 0..3 -> points
typetab:    db 0, 0, 1, 1, 2, 0, 1, 3          ; random 0..7 -> type (1 in 8 is a rotten apple)

 ;--------------------- OBJECT LOCATION ----------------------------
 ; remember we defined NUMOBJ as 4 => we have 4 apples at any given time
 ; so we maintain the following variables for each apple

objrow:     dw 0, 0, 0, 0            ; row position of each apple => objrow+2 = apple 2, objrow+4 = apple 3, etc.
objcol:     dw 0, 0, 0, 0            ; col position of each apple
objtype:    dw 0, 0, 0, 0            ; type: (green, red, golden, rotten)

score:      dw 0                     ; live score display
playercol:  dw 38
fallcount:  dw 0
gameover:   dw 0            ; 0 = time ran out, 1 = rotten apple caught
starttick:  dw 0
lasttick:   dw 0
seed:       dw 0

strtitle:     db 'A P P L E   C A T C H', 0
strsub:       db 'A Falling Apple Collection Game', 0
strgreen:     db 'Green Apple   = 5 points', 0
strred:       db 'Red Apple     = 10 points', 0
strgold:      db 'Golden Apple  = 15 points', 0
strrottinfo:  db 'Rotten Apple  = Game Over!', 0
strbasket:    db 'Basket        = move with LEFT / RIGHT arrows', 0
strtwomin:    db 'Catch as many apples as you can in 2 minutes!', 0
strenter:     db 'Press ENTER to Start', 0
stresc:       db 'Press ESC to quit', 0
strhudtitle:  db 'APPLE CATCH', 0
strtimelbl:   db 'Time:       ', 0
strscorelbl:  db 'Score:       ', 0
strgameover:  db 'G A M E   O V E R', 0
strtimeup:    db 'Time is up!', 0
strrotthit:   db 'You caught a rotten apple!', 0
strfinal:     db 'Final Score: ', 0
strreplay:    db 'Press ENTER to play again or ESC to quit', 0

; shukar alhamdullilah jan chuti