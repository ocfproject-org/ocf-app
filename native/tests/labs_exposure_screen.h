// SPDX-License-Identifier: Apache-2.0
#ifndef OCF_LABS_EXPOSURE_SCREEN_H
#define OCF_LABS_EXPOSURE_SCREEN_H

#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>

namespace ocf::labs::exposure {

// A cheap triage screen, not WCAG conformance: fixed camera, SDR, adjacent
// frames only, whole-viewport area only. It reports candidates, never "safe".
template<unsigned width, unsigned height, unsigned fps = 30>
class Screen {
 public:
  static constexpr unsigned pixels = width * height;
  using Frame = std::array<uint8_t, pixels * 4>;

  struct Result {
    double generalStep{}, redStep{}, generalFour{}, redFour{};
    double maxFrameMean{}, minFrameMean{1.0};
  } summary;

  Screen() {
    for (unsigned i = 0; i < lut_.size(); ++i) {
      const auto encoded = i / 255.0;
      lut_[i] = encoded <= .04045 ? encoded / 12.92
                                 : std::pow((encoded + .055) / 1.055, 2.4);
    }
  }

  void push(const Frame& image) {
    unsigned generalStep = 0, redStep = 0, generalFour = 0, redFour = 0;
    double sum = 0;
    const auto slot = frames_ % fps;
    for (unsigned i = 0; i < pixels; ++i) {
      const double r = lut_[image[4 * i]];
      const double g = lut_[image[4 * i + 1]];
      const double b = lut_[image[4 * i + 2]];
      const double y = .2126729 * r + .7151522 * g + .0721750 * b;
      const double x = .4124564 * r + .3575761 * g + .1804375 * b;
      const double z = .0193339 * r + .1191920 * g + .9503041 * b;
      const double denominator = x + 15.0 * y + 3.0 * z;
      const Sample current = {
          y, denominator > 0 ? 4 * x / denominator : 0,
          denominator > 0 ? 9 * y / denominator : 0,
          r + g + b > 0 && r / (r + g + b) >= .8,
      };
      sum += y;
      if (frames_ != 0) {
        auto& prior = previous_[i];
        const auto dy = current.y - prior.y;
        const int general = std::abs(dy) >= .1 && std::min(prior.y, current.y) < .8
            ? (dy > 0 ? 1 : -1) : 0;
        const auto du = current.u - prior.u, dv = current.v - prior.v;
        // Black has no defined chromaticity, so a black/red transition is
        // retained as a candidate rather than waived.
        const int red = current.red != prior.red && du * du + dv * dv > .04
            ? (current.red ? 1 : -1) : 0;
        generalStep += general != 0;
        redStep += red != 0;
        generalFour += observe(general_[i], slot, general);
        redFour += observe(red_[i], slot, red);
      }
      previous_[i] = current;
    }
    summary.generalStep = std::max(summary.generalStep, generalStep / double(pixels));
    summary.redStep = std::max(summary.redStep, redStep / double(pixels));
    summary.generalFour = std::max(summary.generalFour, generalFour / double(pixels));
    summary.redFour = std::max(summary.redFour, redFour / double(pixels));
    summary.maxFrameMean = std::max(summary.maxFrameMean, sum / pixels);
    summary.minFrameMean = std::min(summary.minFrameMean, sum / pixels);
    ++frames_;
  }

 private:
  struct Sample { double y{}, u{}, v{}; bool red{}; };
  struct State {
    std::array<uint8_t, fps> pairs{};
    unsigned last{}, sum{};
    int sign{};
  };

  bool observe(State& state, unsigned slot, int direction) {
    state.sum -= state.pairs[slot];
    state.pairs[slot] = 0;
    if (direction != 0) {
      if (state.sign == -direction && frames_ - state.last <= fps / 2) {
        state.pairs[slot] = 1;
        ++state.sum;
        state.sign = 0;  // Pairs do not share transitions.
      } else {
        state.sign = direction;
        state.last = frames_;
      }
    }
    return state.sum >= 4;
  }

  std::array<double, 256> lut_{};
  std::array<Sample, pixels> previous_{};
  std::array<State, pixels> general_{}, red_{};
  unsigned frames_{};
};

}  // namespace ocf::labs::exposure

#endif
