#pragma once
#include <flutter_linux/flutter_linux.h>
#include <optional>
#include <string>
struct OcfLinuxPreset { std::string file, textures; };
FlMethodChannel* ocf_linux_attach_pack(FlEngine*);
std::optional<OcfLinuxPreset> ocf_linux_find_preset(const std::string& name);

FlMethodChannel* ocf_linux_attach_motion_choice(FlEngine*);
