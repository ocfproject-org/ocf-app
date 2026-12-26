#!/usr/bin/env python3
"""Double sealed-box transfer; inner ciphertext is for GitHub, outer for Pop."""
import base64
import ctypes as C
import ctypes.util
import hashlib
import json


def require(ok,message):
    if not ok:raise ValueError(message)


def b64(data):return base64.b64encode(data).decode('ascii')


def decode(value,length=None):
    require(isinstance(value,str) and len(value)<=16384,'Invalid encoded transfer material')
    data=base64.b64decode(value,validate=True)
    require(b64(data)==value and (length is None or len(data)==length),'Invalid encoded length')
    return data


def canonical(value):return json.dumps(value,sort_keys=True,separators=(',',':'),ensure_ascii=True).encode()


def digest(data):return hashlib.sha256(data).hexdigest()


class Sodium:
    def __init__(self):
        path=ctypes.util.find_library('sodium');require(path,'Required libsodium runtime unavailable')
        self.lib=C.CDLL(path);require(self.lib.sodium_init()>=0,'libsodium initialization failed')
        for name,expected in (('crypto_box_publickeybytes',32),('crypto_box_secretkeybytes',32),('crypto_box_sealbytes',48)):
            f=getattr(self.lib,name);f.restype=C.c_size_t;require(f()==expected,'Unexpected libsodium sealed box format')
        self.lib.crypto_box_keypair.argtypes=[C.c_void_p,C.c_void_p]
        self.lib.crypto_box_seal.argtypes=[C.c_void_p,C.c_void_p,C.c_ulonglong,C.c_void_p]
        self.lib.crypto_box_seal_open.argtypes=[C.c_void_p,C.c_void_p,C.c_ulonglong,C.c_void_p,C.c_void_p]
        self.lib.sodium_memzero.argtypes=[C.c_void_p,C.c_size_t]
    def pair(self):
        pk=C.create_string_buffer(32);sk=C.create_string_buffer(32)
        require(self.lib.crypto_box_keypair(pk,sk)==0,'Ephemeral local key generation failed')
        out=pk.raw,sk.raw;self.lib.sodium_memzero(sk,32);return out
    def seal(self,message,pk):
        require(isinstance(message,bytes) and 0<len(message)<=8192 and len(pk)==32,'Invalid sealed-box input')
        buf=C.create_string_buffer(message,len(message));out=C.create_string_buffer(len(message)+48)
        try:require(self.lib.crypto_box_seal(out,buf,len(message),pk)==0,'Sealed box failed');return out.raw
        finally:self.lib.sodium_memzero(buf,len(message))
    def open(self,cipher,pk,sk):
        require(isinstance(cipher,bytes) and 48<len(cipher)<=8240 and len(pk)==len(sk)==32,'Invalid sealed-box ciphertext')
        out=C.create_string_buffer(len(cipher)-48)
        try:require(self.lib.crypto_box_seal_open(out,cipher,len(cipher),pk,sk)==0,'Authenticated outer encryption failed');return out.raw
        finally:self.lib.sodium_memzero(out,len(out))


def transfer_payload(secret,destination_pk,outer_pk,binding,sodium=None):
    s=sodium or Sodium();require(isinstance(secret,bytes) and 1<=len(secret)<=1024,'Invalid source password size')
    require(len(destination_pk)==len(outer_pk)==32 and destination_pk!=outer_pk,'Independent destination/local public keys required')
    inner=s.seal(secret,destination_pk)
    body=canonical({'binding':binding,'encrypted_value':b64(inner)})
    return s.seal(body,outer_pk)


def unwrap_ciphertext_only(outer_cipher,outer_pk,outer_sk,expected,sodium=None):
    s=sodium or Sodium();raw=s.open(outer_cipher,outer_pk,outer_sk);obj=json.loads(raw)
    require(isinstance(obj,dict) and set(obj)=={'binding','encrypted_value'} and canonical(obj)==raw and obj['binding']==expected,'Transfer binding or canonical envelope changed')
    inner=decode(obj['encrypted_value']);require(48<len(inner)<=1072,'Invalid inner GitHub secret ciphertext')
    # Actual local transfer never opens the inner sealed box.
    return {'encrypted_value':obj['encrypted_value'],'key_id':expected['destination_key_id']}
