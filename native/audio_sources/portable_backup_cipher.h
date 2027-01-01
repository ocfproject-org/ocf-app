// SPDX-License-Identifier: Apache-2.0
#pragma once
#include <cstdint>
#include <string>
#include <vector>
namespace ocf::audio_sources {
using Bytes = std::vector<std::uint8_t>;
// Same exact Android OCFSRC01 envelope, PBKDF2-HMAC-SHA256 600000 rounds,
// AES-256-GCM, random salt and nonce, complete authenticated header.
Bytes seal_backup(const Bytes& plaintext,const std::string& utf8_password);
Bytes open_backup(const Bytes& envelope,const std::string& utf8_password);
// Platform local encryption key must come exclusively from real OS key store.
Bytes seal_local_record(const Bytes& plaintext,const Bytes& key);
Bytes open_local_record(const Bytes& envelope,const Bytes& key);
}
