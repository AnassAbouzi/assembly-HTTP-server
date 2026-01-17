.intel_syntax noprefix
.global _start

.equ AF_INET,       2
.equ SOCK_STREAM,   1
.equ O_RDONLY,      0
.equ O_WRONLY,      1
.equ O_CREAT,       64

.section .bss
    .lcomm request_buf, 1024
    .lcomm content_buf, 1024
    .lcomm path_buf, 16    

.section .data
# struct sockaddr_in (16 bytes):
#   sa_family_t sin_family;   (2)
#   in_port_t   sin_port;     (2)  network byte order
#   in_addr     sin_addr;     (4)
#   uint8_t     sin_zero[8];  (8)
#

addr:
    .word AF_INET
    .word 0x5000        # htons(80)
    .long 0             # htonl(INADDR_ANY) = 0.0.0.0
    .quad 0             # padding (sin_zero)

http_response:
    .ascii "HTTP/1.0 200 OK\r\n\r\n"

.section .text
_start:
#socket(AF_INET, SOCK_STREAM, 0)
mov rdi, AF_INET
mov rsi, SOCK_STREAM
mov rdx, 0
mov rax, 41
syscall

mov rbx, rax #storing the fd

#bind(fd, &add, 16)
mov rdi, rbx
lea rsi, [addr]
mov rdx, 16
mov rax, 49
syscall

#listen(fd, 100)
mov rdi, rbx
mov rsi, 0
mov rax, 50
syscall

parent:
#accept(fd, &addr, addrlen)
mov rdi, rbx
mov rsi, 0  # we don't care who connects to our socket
mov rdx, 0
mov rax, 43
syscall

mov r8, rax

#fork()
mov rax, 57
syscall

test rax, rax
jz child # rax == 0 --> child

#close(fd)
mov rdi, r8
mov rax, 3
syscall

jmp parent

child :

#close(fd)
mov rdi, rbx
mov rax, 3
syscall

#read(fd, &buffer, len)
mov rdi, r8
lea rsi, [request_buf]
mov rdx, 1024
mov rax, 0
syscall

cmp byte ptr [request_buf], 'G'
je GET # if the first character is G = 47 then do a get request other wise do a post request

POST :

lea rdi, [request_buf + 5]
mov r9, 0

copy_post :
cmp byte ptr [rdi + r9], ' '
je done_copy_post
mov cl, byte ptr [rdi + r9]
mov byte ptr [path_buf + r9], cl
inc r9
jmp copy_post
done_copy_post :
mov byte ptr [path_buf + r9], 0

mov r9, 0
mov rdx, 0
get_content :
cmp dword ptr [request_buf + r9], 0x0a0d0a0d
je found_content
inc r9
jmp get_content
found_content :
add r9, 4
sub rax, r9
mov rbx, rax # saving the length of the content
copy_content:
cmp rax, 0
je done_copy_content
mov cl, byte ptr [request_buf + r9]
mov byte ptr [content_buf + rdx], cl
inc rdx
dec rax
inc r9
jmp copy_content
done_copy_content :
mov byte ptr [content_buf + rdx], 0

#open(&path, O_wronly)
lea rdi, [path_buf]
mov rsi, (O_WRONLY | O_CREAT)
mov rdx, 0777
mov rax, 2
syscall

mov r10, rax

#write(fd, &buffer, len)
mov rdi, r10
lea rsi, [content_buf]
mov rdx, rbx
mov rax, 1
syscall

#close(fd)
mov rdi, r10
mov rax, 3
syscall

#write(fd, &buffer, len)
mov rdi, r8
lea rsi, [http_response]
mov rdx, 19
mov rax, 1
syscall


jmp done

GET :

lea rdi, [request_buf + 4]
mov r9, 0

copy_get :
cmp byte ptr [rdi + r9], ' '
je done_copy_get
mov cl, byte ptr [rdi + r9]
mov byte ptr [path_buf + r9], cl
inc r9
jmp copy_get
done_copy_get :
mov byte ptr [path_buf + r9], 0

#open(&path, O_rdonly)
lea rdi, [path_buf]
mov rsi, O_RDONLY
mov rdx, 0
mov rax, 2
syscall

mov r10, rax

#read(fd, &buffer, len)
mov rdi, r10
lea rsi, [content_buf]
mov rdx, 1024
mov rax, 0
syscall

mov r12, rax

#close(fd)
mov rdi, r10
mov rax, 3
syscall

#write(fd, &buffer, len)
mov rdi, r8
lea rsi, [http_response]
mov rdx, 19
mov rax, 1
syscall

#write(fd, &buffer, len)
mov rdi, r8
lea rsi, [content_buf]
mov rdx, r12
mov rax, 1
syscall

done :

#close(fd)
mov rdi, r8
mov rax, 3
syscall

#exit(0)
mov rdi, 0
mov rax, 60
syscall
