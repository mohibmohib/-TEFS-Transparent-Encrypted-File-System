# ─────────────────────────────────────────────────────────────────────────────
# Transparent Encrypted File System – Makefile
# Targets: all, install-deps, clean
# Requires: libfuse3-dev, libssl-dev, build-essential
# ─────────────────────────────────────────────────────────────────────────────

CXX := g++

# ── FUSE3 flags: try pkg-config first, fall back to known Debian paths ────────
FUSE_CFLAGS := $(shell pkg-config --cflags fuse3 2>/dev/null || \
                echo "-D_FILE_OFFSET_BITS=64 -I/usr/include/fuse3")
FUSE_LIBS   := $(shell pkg-config --libs fuse3 2>/dev/null || \
                echo "-lfuse3 -lpthread")

# ── OpenSSL flags ─────────────────────────────────────────────────────────────
SSL_CFLAGS  := $(shell pkg-config --cflags openssl 2>/dev/null || echo "")
SSL_LIBS    := $(shell pkg-config --libs   openssl 2>/dev/null || echo "-lssl -lcrypto")

# ── Compiler / linker flags ───────────────────────────────────────────────────
CXXFLAGS := -std=c++17 -Wall -Wextra -g $(FUSE_CFLAGS) $(SSL_CFLAGS)
LDFLAGS  := $(FUSE_LIBS) $(SSL_LIBS)

TARGET := tefs
SRC    := main.cpp

# ── Default target ────────────────────────────────────────────────────────────
all: $(TARGET)

$(TARGET): $(SRC)
	$(CXX) $(CXXFLAGS) -o $@ $^ $(LDFLAGS)
	@echo "✓ Build successful → ./$(TARGET)"

# ── Install build dependencies (requires sudo) ────────────────────────────────
install-deps:
	sudo apt-get update
	sudo apt-get install -y build-essential pkg-config libfuse3-dev fuse3 libssl-dev

# ── Clean ─────────────────────────────────────────────────────────────────────
clean:
	rm -f $(TARGET)

.PHONY: all install-deps clean
