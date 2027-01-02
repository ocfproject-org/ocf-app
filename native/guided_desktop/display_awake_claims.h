// SPDX-License-Identifier: Apache-2.0
#pragma once
#include <cstdint>
#include <set>

namespace ocf::guided {
// Only display-idle inhibition while a visible guided route owns a claim.
// A stale route's release must never remove another route's claim.
class DisplayAwakeClaims {
 public:
  bool Set(int64_t owner, bool enabled) {
    if (owner <= 0) return false;
    if (enabled) {
      if (owners_.size() >= 128 && !owners_.count(owner)) return false;
      owners_.insert(owner);
    } else {
      owners_.erase(owner);
    }
    return true;
  }
  void SetForeground(bool visible) { foreground_ = visible; }
  void Clear() { owners_.clear(); foreground_ = false; }
  bool Desired() const { return foreground_ && !owners_.empty(); }
 private:
  std::set<int64_t> owners_;
  bool foreground_ = false;
};
}  // namespace ocf::guided
