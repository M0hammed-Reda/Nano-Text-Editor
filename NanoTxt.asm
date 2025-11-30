.MODEL SMALL
.STACK 100H

;=========================================================
; SECTION: DATA SEGMENT (MERGED ALL)
;=========================================================
.DATA
    ; --- MENU STRINGS ---
    titleMsg    db '=== SUPER TEXT EDITOR v4.0 ===',0Dh,0Ah,'$'
    opt1        db ' 1) Open Existing File',0Dh,0Ah,'$'
    opt2        db ' 2) Start New File',0Dh,0Ah,'$'
    opt3        db ' 3) Exit',0Dh,0Ah,'$'
    lineBar     db '--------------------------------------',0Dh,0Ah,'$'
    statusMsg   db ' Select Option: $'

    ; --- EDITOR UI STRINGS ---
    HEADER_TXT DB '  EDITOR MODE | F1: Save | ESC: Main Menu                                       $'
    
    ; --- EDITOR VARIABLES ---
    CUR_X       DB  0       
    CUR_Y       DB  1       
    
    ; --- FILE & BUFFER VARIABLES ---
    buffer      db 4000 dup ('$') 
    bufferIndex dw 0 
    
    lineBreak   dw 200 dup(0)
    lineCount   dw 1
    
    handleFile  dw ?             
    userFileName db 50 dup(0)
    promptMsg   db 13, 10, "Filename: ",'$' 
    
    msgReadError  db 13, 10, "Error: Read Fail!", 13, 10, "$" 
    msgOpenError  db 13, 10, "Error: Open Fail!",13,10,"$"
    msgWriteError db 13, 10, "Error: Write Fail",13,10,'$'
    msgOK         db 13, 10, " Saved Successfully! Press Key...$"

;=========================================================
; SECTION: MAIN CODE
;=========================================================
.CODE
MAIN PROC FAR
    .startup

;---------------------------------------------------------
; START: SHOW MAIN MENU
;---------------------------------------------------------
SHOW_MENU_LOOP:
    ; 1. Clear Screen (Blue Background for Menu)
    MOV AX, 0600H
    MOV BH, 1FH     ; White on Blue
    MOV CX, 0000H
    MOV DX, 184FH
    INT 10H
    
    ; 2. Set Cursor to Top
    MOV AH, 02H
    MOV BH, 00H
    MOV DX, 0000H
    INT 10H
    
    ; 3. Print Menu Options
    LEA DX, titleMsg
    CALL PrintString
    LEA DX, lineBar
    CALL PrintString
    LEA DX, opt1
    CALL PrintString
    LEA DX, opt2
    CALL PrintString
    LEA DX, opt3
    CALL PrintString
    LEA DX, lineBar
    CALL PrintString
    LEA DX, statusMsg
    CALL PrintString

WAIT_MENU_KEY:
    MOV AH, 00H
    INT 16H
    
    CMP AL, '1'
    JE  MENU_OPEN_FILE
    
    CMP AL, '2'
    JE  MENU_NEW_FILE
    
    CMP AL, '3'
    JE  EXIT_FULL_PROGRAM
    
    JMP WAIT_MENU_KEY

;---------------------------------------------------------
; MENU ACTIONS
;---------------------------------------------------------
MENU_NEW_FILE:
    CALL clear_buffer
    JMP START_EDITOR

MENU_OPEN_FILE:
    ; Show prompt on clean line
    LEA DX, promptMsg
    CALL PrintString
    
    CALL LoadFile
    ; If load success (or fail), we go to editor anyway (empty or loaded)
    JMP START_EDITOR

EXIT_FULL_PROGRAM:
    MOV AX, 0600H   ; Clear screen before exit
    MOV BH, 07H
    MOV CX, 0000H
    MOV DX, 184FH
    INT 10H
    
    MOV AH, 4CH
    INT 21H

;=========================================================
; THE EDITOR CORE (MERGED A + B)
;=========================================================
START_EDITOR:
    ; Draw Editor GUI (Black & White)
    CALL DRAW_EDITOR_GUI
    
    ; Show loaded text (if any)
    CALL REFRESH_SCREEN
    
    ; Reset Cursor Logic
    ;; MOV CUR_X, 0
    ;MOV CUR_Y, 1
    CALL UPDATE_CURSOR

READ_LOOP:
    MOV AH, 00H
    INT 16H

    ; --- ESC GOES BACK TO MENU ---
    CMP AL, 27      
    JNE CHECK_F1
    JMP SHOW_MENU_LOOP  ; <--- Back to Menu

CHECK_F1:
    CMP AH, 3BH     ; F1 Key (Save)
    JNE CHECK_ARROWS
    JMP DO_SAVE

CHECK_ARROWS:
    CMP AL, 0       ; Extended keys
    JNE CHECK_ENTER
    JMP HANDLE_ARROWS

CHECK_ENTER:
    CMP AL, 13      ; Enter
    JNE CHECK_BACKSPACE
    JMP HANDLE_ENTER_KEY

CHECK_BACKSPACE:
    CMP AL, 08      ; Backspace
    JNE GO_PRINT
    JMP HANDLE_BACKSPACE_KEY

GO_PRINT:
    JMP PRINT_AND_STORE_CHAR

; --- TRAMPOLINES ---
DO_SAVE:
    ; Go to footer to ask for name/save
    MOV CUR_Y, 23
    MOV CUR_X, 0
    CALL UPDATE_CURSOR
    
    CALL SaveOrAppend
    
    ; Restore Editor View
    CALL DRAW_EDITOR_GUI
    CALL REFRESH_SCREEN
    JMP READ_LOOP

; -------------------------------------------------
; LOGIC HANDLERS (SAME AS BEFORE)
; -------------------------------------------------
HANDLE_ARROWS:
    CMP AH, 48H     ; Up
    JNE TRY_DOWN
    JMP MOVE_UP
TRY_DOWN:
    CMP AH, 50H     ; Down
    JNE TRY_LEFT
    JMP MOVE_DOWN
TRY_LEFT:
    CMP AH, 4BH     ; Left
    JNE TRY_RIGHT
    JMP MOVE_LEFT
TRY_RIGHT:
    CMP AH, 4DH     ; Right
    JNE BACK_TO_LOOP
    JMP MOVE_RIGHT
BACK_TO_LOOP:
    JMP READ_LOOP

HANDLE_ENTER_KEY:
    CMP CUR_Y, 22
    JAE SKIP_ENTER_JMP
    
    MOV AL, 13
    CALL add_char
    MOV AL, 10
    CALL add_char
    CALL new_line   
    
    INC CUR_Y
    MOV CUR_X, 0
    JMP APPLAY_MOVE

SKIP_ENTER_JMP:
    JMP READ_LOOP

HANDLE_BACKSPACE_KEY:
    CMP CUR_X, 0
    JE  BACK_TO_LOOP_2 
    
    CALL del_char
    
    DEC CUR_X
    CALL UPDATE_CURSOR
    MOV AH, 02H
    MOV DL, ' '
    INT 21H
    JMP APPLAY_MOVE

BACK_TO_LOOP_2:
    JMP READ_LOOP

PRINT_AND_STORE_CHAR:
    CALL add_char 
    MOV AH, 0EH
    INT 10H
    INC CUR_X
    
    CMP CUR_X, 80   
    JE  RESET_LINE_WRAP
    JMP READ_LOOP

RESET_LINE_WRAP:
    CMP CUR_Y, 22
    JB  DO_ACTUAL_WRAP
    JMP READ_LOOP
DO_ACTUAL_WRAP:
    MOV CUR_X, 0
    INC CUR_Y
    JMP READ_LOOP

; --- NAVIGATION ---
MOVE_UP:
    CMP CUR_Y, 1    
    JE  JMP_READ_LOOP_HELPER
    DEC CUR_Y
    JMP APPLAY_MOVE
MOVE_DOWN:
    CMP CUR_Y, 22   
    JE  JMP_READ_LOOP_HELPER
    INC CUR_Y
    JMP APPLAY_MOVE
MOVE_LEFT:
    CMP CUR_X, 0
    JE  JMP_READ_LOOP_HELPER
    DEC CUR_X
    JMP APPLAY_MOVE
MOVE_RIGHT:
    CMP CUR_X, 79
    JE  JMP_READ_LOOP_HELPER
    INC CUR_X
    JMP APPLAY_MOVE

JMP_READ_LOOP_HELPER:
    JMP READ_LOOP
APPLAY_MOVE:
    CALL UPDATE_CURSOR
    JMP READ_LOOP

MAIN ENDP

;=========================================================
; SECTION: PROCEDURES
;=========================================================

PrintString PROC
    MOV AH, 09H
    INT 21H
    RET
PrintString ENDP

DRAW_EDITOR_GUI PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX

    ; Black BG for Editor
    MOV AX, 0600H    
    MOV BH, 07H      
    MOV CX, 0000H    
    MOV DX, 184FH    
    INT 10H

    ; Header Bar (Inverse)
    MOV AX, 0600H
    MOV BH, 70H      
    MOV CX, 0000H    
    MOV DX, 004FH    
    INT 10H

    ; Header Text
    MOV AH, 02H      
    MOV BH, 00H
    MOV DX, 0000H    
    INT 10H
    LEA DX, HEADER_TXT
    CALL PrintString

    POP DX
    POP CX
    POP BX
    POP AX
    RET
DRAW_EDITOR_GUI ENDP

UPDATE_CURSOR PROC
    PUSH AX
    PUSH BX
    PUSH DX
    MOV AH, 02H
    MOV BH, 00H
    MOV DH, CUR_Y
    MOV DL, CUR_X
    INT 10H
    POP DX
    POP BX
    POP AX
    RET
UPDATE_CURSOR ENDP

REFRESH_SCREEN PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI

    MOV CUR_X, 0
    MOV CUR_Y, 1    
    CALL UPDATE_CURSOR
    
    MOV SI, 0
DRAW_LOOP:
    CMP SI, bufferIndex
    JAE DONE_DRAWING
    
    MOV AL, buffer[SI]
    CMP AL, 13
    JE HANDLE_NEWLINE_DRAW
    CMP AL, 10
    JE SKIP_CHAR_DRAW 
    
    MOV AH, 0EH
    INT 10H
    INC CUR_X
    CMP CUR_X, 80
    JE WRAP_LINE_DRAW
    JMP NEXT_CHAR_DRAW

HANDLE_NEWLINE_DRAW:
    INC CUR_Y
    MOV CUR_X, 0
    CALL UPDATE_CURSOR
    JMP NEXT_CHAR_DRAW

WRAP_LINE_DRAW:
    INC CUR_Y
    MOV CUR_X, 0
    CALL UPDATE_CURSOR
    JMP NEXT_CHAR_DRAW

SKIP_CHAR_DRAW:
    JMP NEXT_CHAR_DRAW

NEXT_CHAR_DRAW:
    INC SI
    CMP CUR_Y, 23
    JAE DONE_DRAWING
    JMP DRAW_LOOP

DONE_DRAWING:
    CALL UPDATE_CURSOR
    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
REFRESH_SCREEN ENDP

; --- JUMP HELPERS FOR FILE OPS ---
JmpOpenError:
    JMP OpenErrorLabel
JmpWriteError:
    JMP WriteErrorLabel
JmpReadError:
    JMP ReadErrorLabel

OpenErrorLabel:
    lea dx,msgOpenError
    call PrintString
    ; Wait key
    mov ah, 00h
    int 16h
    ret             
WriteErrorLabel:
    lea dx ,msgWriteError
    call PrintString
    mov ah, 00h
    int 16h
    ret
ReadErrorLabel:              
    lea dx, msgReadError
    call PrintString
    mov ah, 00h
    int 16h
    ret

; --- BUFFER & FILE LOGIC (B) ---
add_char proc near
    push bx         
    mov bx,bufferIndex
    mov buffer[bx],al
    inc bufferIndex
    pop bx
    ret
add_char endp
    
del_char proc near 
    push bx
    cmp bufferIndex,0
    jz finish_del
    dec bufferIndex 
    mov bx , bufferIndex
    mov buffer[bx],'$'
finish_del:
    pop bx
    ret
del_char endp

new_line proc near
    push ax
    push bx
    mov ax , bufferIndex
    mov bx,lineCount
    SHL bx,1   
    mov lineBreak[bx],ax 
    inc lineCount
    pop bx
    pop ax
    ret
new_line endp

clear_buffer proc near
    push cx
    push si
    push ax
    cmp bufferIndex,0
    je skipClearLoop
    mov cx ,bufferIndex
    mov si ,offset buffer
clearLoop:
    mov byte ptr [si],'$'
    inc si
    loop clearLoop
skipClearLoop:
    mov bufferIndex,0
    mov lineCount,1
    mov cx , 200 
    mov si, offset lineBreak
clearLines:
    mov word ptr [si] ,0 
    add si,2
    loop clearLines
    pop ax
    pop si
    pop cx
    ret
clear_buffer endp

ReadFileName proc
    push ax
    push si
    push cx
    
    mov si, offset userFileName
    mov cx,49 
InputLoop:
    mov ah, 01h
    int 21h
    cmp al, 13
    je EndInput     
    mov [si], al
    inc si
    jmp InputLoop
EndInput:
    mov byte ptr [si], 0
    pop cx
    pop si
    pop ax
    ret
ReadFileName ENDP

CreateFile PROC
    mov ah,3ch
    mov cx,0    
    lea dx,userFileName
    int 21h     
    jnc CreateOK
    jmp JmpOpenError
CreateOK:
    mov handleFile, ax
    ret
CreateFile endp

LoadFile proc
    call clear_buffer
    call ReadFileName
    mov ah,3Dh             
    mov al,0               
    lea dx, userFileName
    int 21h
    jnc OpenOK
    jmp JmpOpenError
OpenOK:
    mov handleFile, ax
    mov ah,3Fh             
    mov bx, handleFile
    lea dx, buffer
    mov cx, 4000          
    int 21h
    jnc ReadOK
    jmp JmpReadError
ReadOK:
    mov bufferIndex, ax    
    mov bx, bufferIndex
    mov buffer[bx], '$'    
    call ReconstructLines
    call CloseFiles
    ret
LoadFile endp

ReconstructLines PROC
    push si
    push bx
    push ax
    mov lineCount,1
    mov lineBreak[0],0
    mov si,0
ScanText:
    cmp si,bufferIndex
    jae DoneScanning
    cmp buffer[si],13
    jne NextChar
    add si, 2  
    mov bx,lineCount
    shl bx,1   
    mov ax ,si
    mov lineBreak[bx],ax
    inc lineCount
    jmp ScanText
    NextChar:
    inc si
    jmp ScanText
    DoneScanning:
    pop ax
    pop bx
    pop si
    ret
ReconstructLines endp

WriteToFile Proc
    mov ah,40h  
    int 21h
    jnc WriteOK
    jmp JmpWriteError
WriteOK:
    ret
WriteToFile endp

CloseFiles proc
    mov ah,3Eh
    mov bx,handleFile 
    int 21h
    ret
CloseFiles endp

AppendText proc
    mov bx,handleFile
    lea dx,buffer
    mov cx,bufferIndex
    call WriteToFile
    ret
AppendText endp   

SaveOrAppend PROC
    cmp userFileName[0], 0
    jne SkipAskName       
    ; Prompt for filename if new
    lea dx, promptMsg
    call PrintString
    call ReadFileName
SkipAskName:
    call CreateFile
    call AppendText
    call CloseFiles
    mov handleFile, 0
    lea dx, msgOK
    call PrintString
    mov ah, 00h
    int 16h
    ret
SaveOrAppend ENDP

END MAIN