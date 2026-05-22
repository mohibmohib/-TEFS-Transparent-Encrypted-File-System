# Transparent Encrypted File System (TEFS)
### BS Cyber Security · Operating Systems Project

---

## 1. Project Overview

The Transparent Encrypted File System (TEFS) is a userspace daemon built using **FUSE** (Filesystem in Userspace) and **OpenSSL**. It acts as a cryptographic passthrough layer that intercepts all file system operations and transparently encrypts data on-the-fly before storing it on the physical hard drive.

### Directory Structure
* **Visible Mount Point (`~/secure_vault`)**: This is the decrypted, virtual interface. Users and applications interact with this directory as if it were a normal folder.
* **Hidden Backing Store (`~/.hidden_store`)**: This is where the physical files are actually saved on the disk. All data here is strictly AES-256 encrypted ciphertext. 

---

## 2. Core Architecture & Cryptography

### Encryption Standard: AES-256-CTR
This project uses the **Advanced Encryption Standard (AES)** with a 256-bit key operating in **Counter Mode (CTR)**. 

**Why CTR Mode?**
Standard block ciphers like CBC require data to be padded to block sizes and are difficult to seek through. CTR turns AES into a stream cipher. This allows FUSE to jump to any random byte offset in a file (`pread` / `pwrite`) and mathematically calculate the exact counter block needed to decrypt just that specific chunk of data without having to decrypt the entire file from the beginning.

### Offset Math Calculation
When the OS requests a read at `offset = X`:
1. **Block Index**: `X / 16` (Calculates which 16-byte AES counter block the offset resides in).
2. **Block Offset**: `X % 16` (Calculates the specific byte position inside that counter block).
3. The OpenSSL EVP Context is initialized with the modified counter block. The keystream is generated, and the first `X % 16` bytes are discarded so that the keystream aligns perfectly with the file data.

### Key Derivation: PBKDF2
To protect against unauthorized access, the system utilizes **PBKDF2-HMAC-SHA256**.
1. On initial setup, a random 16-byte cryptographic salt is generated and stored in `~/.hidden_store/.vault_salt`.
2. Upon mounting, the terminal prompts the user for a password.
3. The password and salt are hashed together **100,000 times** to securely stretch the password into a robust 32-byte (256-bit) encryption key in RAM. 
4. The password is then securely zeroed out of memory.

---

## 3. Build & Installation Instructions

**Prerequisites (Kali Linux / Debian):**
```bash
sudo apt update
sudo apt install build-essential pkg-config libfuse3-dev fuse3 libssl-dev
```

**Compilation:**
```bash
cd ~/Desktop/OSProject
make
```

**Shortcut Setup (Optional but recommended):**
Add the following aliases to your `~/.zshrc` or `~/.bashrc`:
```bash
alias cyberX='~/Desktop/OSProject/tefs -f ~/secure_vault'
alias cyberX_lock='fusermount3 -u ~/secure_vault'
```
Run `source ~/.zshrc` to apply.

---

## 4. Usage Guide

### Mounting the Vault
To start the daemon and access the vault, open a terminal and type:
```bash
cyberX
```
The system will prompt you for your password. If this is the first time, whatever password you type will become the master password for the vault.

### Transparent Encryption in Action
Once mounted, you can open a new terminal tab and interact with `~/secure_vault`.
* `echo "Top Secret" > ~/secure_vault/test.txt` (Data is encrypted and stored)
* `cat ~/secure_vault/test.txt` (Data is decrypted and returned)
* `xxd ~/.hidden_store/test.txt` (Proves the physical data on disk is encrypted binary)

### Safely Unmounting
When finished, lock the vault to clear the keys from RAM and unmount the directory:
```bash
cyberX_lock
```

---

## 5. Administration

### Changing Your Password
Because this prototype encrypts the raw file data directly with the key derived from your password, changing your password requires a full re-encryption of the vault:
1. Mount the vault using `cyberX` and your old password.
2. Copy all files out of `~/secure_vault` to a safe backup location (decrypting them).
3. Unmount the vault using `cyberX_lock`.
4. Run `rm -rf ~/.hidden_store/*` and `rm -rf ~/.hidden_store/.vault_salt` to wipe the old encrypted data and salt.
5. Mount the vault again using `cyberX` and type your **new** password.
6. Move your plaintext files back into `~/secure_vault` to re-encrypt them under the new key.
7. Delete your temporary plaintext backup.

---

## 6. FUSE Callbacks Implemented

| FUSE Callback | Action | Description |
|---------------|--------|-------------|
| `getattr` | Metadata | Runs `lstat()` to fetch file permissions/size. |
| `readdir` | Metadata | Lists directory contents inside the backing store. |
| `open/create`| File I/O | Opens the physical file descriptor and caches it in FUSE. |
| `read` | **Crypto** | Reads ciphertext from disk, decrypts via AES-CTR, returns plaintext. |
| `write` | **Crypto** | Encrypts plaintext via AES-CTR, writes ciphertext to disk. |
| `unlink/rmdir`| Deletion | Passes deletion commands to the backing store. |

---

## 7. Security Limitations & Future Work
* **Nonce Reuse Risk:** Currently, the Initialization Vector (IV) is static across all files. In CTR mode, this creates a vulnerability if files share the same keystream. Future implementations should generate a random IV per-file and prepend it to the file header.
* **No Integrity Checking:** AES-CTR provides confidentiality but not authentication. An attacker could flip bits in the ciphertext, resulting in predictable changes to the plaintext. Upgrading to AES-GCM (Galois/Counter Mode) or encrypt-then-MAC would prevent tampering.
* **Metadata Exposure:** While file contents are encrypted, file names, directory structures, sizes, and timestamps remain visible in the backing store.
