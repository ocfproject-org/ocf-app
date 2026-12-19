#pragma once
#include <filesystem>
#include <functional>
#include <string>
#include <vector>
namespace ocf::linux_original {
std::vector<std::string> Reopen(const std::filesystem::path& root);
std::vector<std::string> Install(const std::filesystem::path& root,const std::function<void(size_t)>& progress,
                                 const std::function<bool()>& canceled);
}
