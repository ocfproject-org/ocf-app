// SPDX-License-Identifier: Apache-2.0
#pragma once

#include "mixer.hpp"

#include <array>
#include <algorithm>
#include <cmath>
#include <complex>
#include <cstddef>
#include <cstdint>
#include <vector>

namespace ocf {

// Candidate-only measurement of a stationary four-second engine stereo block.
// This is not a Focus classifier, acoustic phase detector, or renderer input.
class LabsSpectrum {
 public:
  struct Pair { double left_hz = 0, right_hz = 0; };
  struct Modulation {
    unsigned channel = 0;
    double carrier_hz = 0, rate_hz = 0, depth = 0;
  };
  struct Result {
    std::array<Pair, 24> pairs{};
    std::array<Modulation, 2> modulation{};
    unsigned pair_count = 0, modulation_count = 0;
    bool ambiguous = false;
  };

  Result measure(const Stereo* stereo, unsigned samples, unsigned rate) {
    Result result;
    if (!stereo || (rate != 32000 && rate != 44100 && rate != 48000) ||
        samples != 4 * rate) return result;
    double sum_left = 0, sum_right = 0;
    for (unsigned i = 0; i < samples; ++i) {
      const double left = stereo[i].left, right = stereo[i].right;
      if (!std::isfinite(left) || !std::isfinite(right) ||
          std::abs(left) >= .999 || std::abs(right) >= .999) {
        result.ambiguous = true;
        return result;
      }
      sum_left += left * left;
      sum_right += right * right;
    }
    if (std::max(sum_left, sum_right) < .000001 * samples) return result;

    unsigned size = 1;
    while (size < samples) size <<= 1;
    if (window_.size() != samples) {
      window_.resize(samples);
      for (unsigned i = 0; i < samples; ++i)
        window_[i] = static_cast<float>(.5 - .5 * std::cos(tau * i / (samples - 1)));
    }
    fft_.resize(size);
    if (twiddles_.size() != size / 2) prepare_twiddles(size);
    std::array<PeakList, 2> lines;
    const auto scale = static_cast<double>(rate) / size;
    for (unsigned channel = 0; channel < 2; ++channel) {
      for (unsigned i = 0; i < samples; ++i)
        fft_[i] = (channel ? stereo[i].right : stereo[i].left) * window_[i];
      std::fill(fft_.begin() + samples, fft_.end(), Complex{});
      transform();
      if (!peak_list(scale, samples, lines[channel])) {
        result.ambiguous = true;
        return result;
      }
    }

    std::array<PeakList, 2> unmatched;
    for (unsigned channel = 0; channel < 2; ++channel)
      for (unsigned i = 0; i < lines[channel].count; ++i) {
        const auto peak = lines[channel].items[i];
        const auto& other = lines[1 - channel];
        auto common = false;
        for (unsigned j = 0; j < other.count; ++j)
          common |= std::abs(peak.hz - other.items[j].hz) <= .30;
        if (!common) unmatched[channel].items[unmatched[channel].count++] = peak;
      }
    for (unsigned i = 0; i < unmatched[0].count; ++i) {
      const auto left = unmatched[0].items[i].hz;
      double right = 0;
      unsigned matches = 0;
      for (unsigned j = 0; j < unmatched[1].count; ++j) {
        const auto candidate = unmatched[1].items[j].hz;
        if (nearly_paired(left, candidate)) {
          ++matches;
          right = candidate;
        }
      }
      if (matches == 0) continue;
      if (matches != 1) {
        result.ambiguous = true;
        continue;
      }
      unsigned reciprocal = 0;
      for (unsigned j = 0; j < unmatched[0].count; ++j)
        if (nearly_paired(right, unmatched[0].items[j].hz)) ++reciprocal;
      if (reciprocal == 1) result.pairs[result.pair_count++] = {left, right};
      else result.ambiguous = true;
    }

    for (unsigned channel = 0; channel < 2; ++channel) {
      const auto& peaks = lines[channel];
      if (peaks.count == 0) continue;
      const auto carrier = *std::max_element(peaks.items.begin(), peaks.items.begin() + peaks.count,
          [](Peak a, Peak b) { return a.magnitude < b.magnitude; });
      unsigned candidates = 0;
      double candidate_rate = 0;
      for (unsigned i = 0; i < peaks.count; ++i) {
        const auto lower = peaks.items[i];
        if (lower.hz >= carrier.hz || !nearly_paired(lower.hz, carrier.hz) ||
            !plausible_sideband(lower, carrier)) continue;
        for (unsigned j = 0; j < peaks.count; ++j) {
          const auto upper = peaks.items[j];
          if (upper.hz <= carrier.hz || !nearly_paired(upper.hz, carrier.hz) ||
              !plausible_sideband(upper, carrier) ||
              std::abs(upper.hz + lower.hz - 2 * carrier.hz) > .16) continue;
          ++candidates;
          candidate_rate = (upper.hz - lower.hz) / 2;
        }
      }
      if (candidates != 1) {
        result.ambiguous |= candidates > 1;
        continue;
      }
      const auto below = projection(stereo, samples, rate, carrier.hz - candidate_rate, channel);
      const auto center = projection(stereo, samples, rate, carrier.hz, channel);
      const auto above = projection(stereo, samples, rate, carrier.hz + candidate_rate, channel);
      if (std::abs(center) <= 1e-20 || std::abs(above) <= 1e-20) continue;
      const auto balance = std::abs(below) / std::abs(above);
      const auto phase = std::arg(below * above / (center * center));
      if (.68 <= balance && balance <= 1.47 && std::abs(phase) <= .38)
        result.modulation[result.modulation_count++] = {
            channel, carrier.hz, candidate_rate,
            (std::abs(below) + std::abs(above)) / std::abs(center)};
    }
    return result;
  }

 private:
  using Complex = std::complex<float>;
  static constexpr double tau = 6.2831853071795864769;
  struct Peak { double hz = 0, magnitude = 0; };
  struct PeakList { std::array<Peak, 24> items{}; unsigned count = 0; };

  static bool nearly_paired(double a, double b) {
    const auto gap = std::abs(a - b);
    return .65 <= gap && gap <= 20;
  }

  static bool plausible_sideband(Peak side, Peak carrier) {
    const auto ratio = side.magnitude / carrier.magnitude;
    return .045 <= ratio && ratio <= .46;
  }

  void transform() noexcept {
    const auto n = fft_.size();
    for (std::size_t i = 1, j = 0; i < n; ++i) {
      auto bit = n >> 1;
      for (; j & bit; bit >>= 1) j ^= bit;
      j ^= bit;
      if (i < j) std::swap(fft_[i], fft_[j]);
    }
    for (std::size_t length = 2; length <= n; length <<= 1) {
      const auto half = length / 2;
      for (std::size_t block = 0; block < n; block += length) {
        for (std::size_t k = 0; k < half; ++k) {
          const auto a = fft_[block + k];
          const auto b = fft_[block + k + half] * twiddles_[k * (n / length)];
          fft_[block + k] = a + b;
          fft_[block + k + half] = a - b;
        }
      }
    }
  }

  void prepare_twiddles(std::size_t size) {
    twiddles_.resize(size / 2);
    for (std::size_t i = 0; i < size / 2; ++i)
      twiddles_[i] = Complex(std::cos(tau * i / size), -std::sin(tau * i / size));
  }

  bool peak_list(double spacing, unsigned samples, PeakList& list) {
    const auto first = static_cast<std::size_t>(std::ceil(75 / spacing));
    const auto last = static_cast<std::size_t>(std::floor(700 / spacing));
    magnitudes_.resize(last - first + 3);
    for (std::size_t i = first - 1; i <= last + 1; ++i)
      magnitudes_[i - (first - 1)] = std::abs(fft_[i]);
    auto lo = magnitudes_.begin() + 1, hi = magnitudes_.end() - 1;
    noise_.assign(lo, hi);
    auto middle = noise_.begin() + noise_.size() / 2;
    std::nth_element(noise_.begin(), middle, noise_.end());
    const auto threshold = std::max({18.0 * *middle, .045 * *std::max_element(lo, hi), .0001 * samples});
    for (std::size_t i = 1; i + 1 < magnitudes_.size(); ++i) {
      if (magnitudes_[i] < threshold || magnitudes_[i] <= magnitudes_[i - 1] ||
          magnitudes_[i] <= magnitudes_[i + 1]) continue;
      if (list.count == list.items.size()) return false;
      const double a = std::log(std::max(magnitudes_[i - 1], 1e-20f));
      const double b = std::log(std::max(magnitudes_[i], 1e-20f));
      const double c = std::log(std::max(magnitudes_[i + 1], 1e-20f));
      const auto correction = .5 * (a - c) / (a - 2 * b + c);
      list.items[list.count++] = {(i + first - 1 + correction) * spacing, magnitudes_[i]};
    }
    return true;
  }

  std::complex<double> projection(const Stereo* stereo, unsigned samples,
                                  unsigned rate, double frequency, unsigned channel) const {
    std::complex<double> sum{}, phase{1, 0};
    const std::complex<double> step(std::cos(tau * frequency / rate),
                                   -std::sin(tau * frequency / rate));
    for (unsigned i = 0; i < samples; ++i) {
      const double value = (channel ? stereo[i].right : stereo[i].left) * window_[i];
      sum += value * phase;
      phase *= step;
    }
    return sum;
  }

  std::vector<float> window_, magnitudes_, noise_;
  std::vector<Complex> fft_, twiddles_;
};

}  // namespace ocf
