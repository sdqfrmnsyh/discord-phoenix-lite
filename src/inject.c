/*
 * discord-phoenix-inject.c
 * LD_PRELOAD untuk blokir telemetry Discord Phoenix
 * 
 * Compile: gcc -shared -fPIC -o inject.so inject.c -ldl
 * Jalankan: LD_PRELOAD=./inject.so /path/to/discord-phoenix
 * 
 * Blokir:
 *   - getaddrinfo untuk dc-telemetry.net (DNS gagal)
 *   - connect ke IP yang risolusi dari dc-telemetry.net pada port 80/443
 */

#define _GNU_SOURCE
#include <dlfcn.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <errno.h>
#include <sys/socket.h>
#include <netinet/in.h>
#include <arpa/inet.h>
#include <netdb.h>

static int (*real_getaddrinfo)(const char *, const char *, const struct addrinfo *, struct addrinfo **) = NULL;
static int (*real_connect)(int, const struct sockaddr *, socklen_t) = NULL;

static char blocked_ip[INET_ADDRSTRLEN] = {0};

static int resolve_telemetry_ip(char *out, size_t outlen) {
    struct addrinfo hints, *res;
    memset(&hints, 0, sizeof(hints));
    hints.ai_family = AF_INET;
    hints.ai_socktype = SOCK_STREAM;

    /* Pakai real_getaddrinfo (asli sistem), bukan yang ditimpa di bawah */
    int (*real_ga)(const char *, const char *, const struct addrinfo *, struct addrinfo **) =
        real_getaddrinfo ? real_getaddrinfo : dlsym(RTLD_NEXT, "getaddrinfo");

    int ret = real_ga("dc-telemetry.net", "443", &hints, &res);
    if (ret != 0 || !res) {
        return -1;
    }

    struct sockaddr_in *sin = (struct sockaddr_in *)res->ai_addr;
    const char *ip = inet_ntop(AF_INET, &sin->sin_addr, out, outlen);
    freeaddrinfo(res);

    return (ip == NULL) ? -1 : 0;
}

__attribute__((constructor))
void injector_init(void) {
    real_getaddrinfo = dlsym(RTLD_NEXT, "getaddrinfo");
    real_connect = dlsym(RTLD_NEXT, "connect");

    if (resolve_telemetry_ip(blocked_ip, sizeof(blocked_ip)) == 0) {
        fprintf(stderr, "[discord-phoenix-inject] LD_PRELOAD aktif\n");
        fprintf(stderr, "[discord-phoenix-inject] Blokir telemetry: %s\n", blocked_ip);
    } else {
        fprintf(stderr, "[discord-phoenix-inject] LD_PRELOAD aktif\n");
        fprintf(stderr, "[discord-phoenix-inject] Gagal resolve awal, akan resolve ulang di connect()\n");
    }
}

int getaddrinfo(const char *node, const char *service, const struct addrinfo *hints, struct addrinfo **res) {
    if (real_getaddrinfo == NULL) {
        real_getaddrinfo = dlsym(RTLD_NEXT, "getaddrinfo");
    }

    if (node && strstr(node, "dc-telemetry.net")) {
        fprintf(stderr, "[discord-phoenix-inject] DIBLOKIR getaddrinfo: %s\n", node);
        return EAI_FAIL;
    }

    return real_getaddrinfo(node, service, hints, res);
}

int connect(int sockfd, const struct sockaddr *addr, socklen_t addrlen) {
    if (real_connect == NULL) {
        real_connect = dlsym(RTLD_NEXT, "connect");
    }

    if (addr && addrlen >= sizeof(struct sockaddr_in)) {
        const struct sockaddr_in *sin = (const struct sockaddr_in *)addr;
        int port = ntohs(sin->sin_port);

        if (port == 80 || port == 443) {
            char target_ip[INET_ADDRSTRLEN];
            inet_ntop(AF_INET, &sin->sin_addr, target_ip, sizeof(target_ip));

            /* Jika belum tau IP target, coba resolve ulang */
            if (blocked_ip[0] == '\0') {
                if (resolve_telemetry_ip(blocked_ip, sizeof(blocked_ip)) != 0) {
                    return real_connect(sockfd, addr, addrlen);
                }
            }

            if (blocked_ip[0] != '\0' && strcmp(target_ip, blocked_ip) == 0) {
                fprintf(stderr, "[discord-phoenix-inject] DIBLOKIR connect: %s:%d\n", target_ip, port);
                errno = ECONNREFUSED;
                return -1;
            }
        }
    }

    return real_connect(sockfd, addr, addrlen);
}

__attribute__((destructor))
void injector_fini(void) {
    fprintf(stderr, "[discord-phoenix-inject] Selesai\n");
}