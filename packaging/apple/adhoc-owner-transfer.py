#!/usr/bin/env python3
"""Encrypt a signed IPA for the one verified owner recipient; never a raw artifact."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import struct
import sys
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import padding, rsa
from cryptography.hazmat.primitives.ciphers.aead import AESGCM

MAGIC = b"OCF-OWNER-IPA-1\n"
MAX_IPA = 512 * 1024 * 1024
MAX_HEADER = 4096
CANDIDATE = "2fa20f6b57a474d6e59ca559c5d3e1fe230496b1"

def require(ok, message):
    if not ok:
        raise ValueError(message)

def canonical(obj):
    return json.dumps(obj, sort_keys=True, separators=(",", ":"), ensure_ascii=True).encode("ascii")

def recipient(key):
    require(isinstance(key, rsa.RSAPublicKey) and key.key_size == 3072 and key.public_numbers().e == 65537,
            "RSA 3072 owner recipient required")
    der = key.public_bytes(serialization.Encoding.DER, serialization.PublicFormat.SubjectPublicKeyInfo)
    return hashlib.sha256(der).hexdigest()

def binding(workflow, run):
    require(re.fullmatch(r"[0-9a-f]{40}", workflow) and re.fullmatch(r"[1-9][0-9]*", run), "Invalid run identity")
    return {"source": CANDIDATE, "version": "0.1.0", "build": "340", "workflow": workflow,
            "run": run, "attempt": 1, "purpose": "owner-registered-device-ios"}

def oaep():
    return padding.OAEP(mgf=padding.MGF1(hashes.SHA256()), algorithm=hashes.SHA256(), label=MAGIC)

def encrypt(data, public, fields):
    require(0 < len(data) <= MAX_IPA, "Invalid IPA size")
    fp = recipient(public)
    key = AESGCM.generate_key(bit_length=256)
    nonce = os.urandom(12)
    wrapped = public.encrypt(key, oaep())
    header = canonical({**fields, "recipient": fp, "nonce": nonce.hex(), "wrapped": wrapped.hex()})
    require(len(header) <= MAX_HEADER, "Header too large")
    lead = MAGIC + struct.pack(">I", len(header)) + header
    return lead + AESGCM(key).encrypt(nonce, data, lead)

def decrypt(envelope, private, fields):
    require(isinstance(private, rsa.RSAPrivateKey), "Invalid owner key")
    fp = recipient(private.public_key())
    require(envelope.startswith(MAGIC) and len(envelope) <= MAX_IPA + MAX_HEADER + len(MAGIC) + 20,
            "Invalid encrypted package")
    n = struct.unpack_from(">I", envelope, len(MAGIC))[0]
    start = len(MAGIC) + 4
    require(0 < n <= MAX_HEADER and len(envelope) > start+n+16, "Invalid length")
    raw = envelope[start:start+n]
    header = json.loads(raw)
    require(canonical(header) == raw and set(header) == set(fields) | {"recipient", "nonce", "wrapped"}
            and all(header[k] == v for k, v in fields.items()) and header["recipient"] == fp,
            "Incorrect owner or candidate/run binding")
    nonce = bytes.fromhex(header["nonce"])
    wrapped = bytes.fromhex(header["wrapped"])
    require(len(nonce) == 12 and len(wrapped) == 384, "Invalid encrypted key")
    key = private.decrypt(wrapped, oaep())
    require(len(key) == 32, "Invalid AES key")
    return AESGCM(key).decrypt(nonce, envelope[start+n:], envelope[:start+n])

def main():
    p = argparse.ArgumentParser()
    p.add_argument("operation", choices=["encrypt", "decrypt"])
    p.add_argument("key", type=Path)
    p.add_argument("input", type=Path)
    p.add_argument("output", type=Path)
    p.add_argument("--workflow", required=True)
    p.add_argument("--run", required=True)
    p.add_argument("--verified-sha", type=Path)
    a = p.parse_args()
    f = binding(a.workflow, a.run)
    require(a.input.is_file() and a.input.stat().st_size <= MAX_IPA + MAX_HEADER + 64, "Input too large")
    data = a.input.read_bytes()
    if a.operation == "encrypt":
        require(a.verified_sha and re.fullmatch(r"[0-9a-f]{64}", a.verified_sha.read_text().strip())
                and hashlib.sha256(data).hexdigest() == a.verified_sha.read_text().strip(), "IPA differs from validation witness")
        result = encrypt(data, serialization.load_pem_public_key(a.key.read_bytes()), f)
    else:
        require(a.verified_sha is None, "Invalid decrypt option")
        result = decrypt(data, serialization.load_pem_private_key(a.key.read_bytes(), password=None), f)
    # Never overwrite or emit plaintext before authentication.
    fd = os.open(a.output, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600)
    with os.fdopen(fd, "wb") as stream:
        stream.write(result)
    print("Owner-private package operation complete:", hashlib.sha256(result).hexdigest())

if __name__ == "__main__":
    try:
        main()
    except Exception:
        sys.exit("Owner-private package transfer failed")
