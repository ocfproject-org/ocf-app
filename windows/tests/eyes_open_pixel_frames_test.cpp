// SPDX-License-Identifier: Apache-2.0
#include "../runner/eyes_open_pixel_frames.h"

#include <array>
#include <atomic>
#include <cassert>
#include <thread>

int main() {
  using ocf::EyesOpenPixelFrames;
  assert(!EyesOpenPixelFrames::Create(0, 2));
  assert(!EyesOpenPixelFrames::Create(641, 2));
  auto frames = EyesOpenPixelFrames::Create(1, 2);
  auto weak = std::weak_ptr<EyesOpenPixelFrames>(frames);
  auto first = frames->Start();
  const std::array<uint8_t, 8> gl{1, 2, 3, 255, 20, 30, 40, 255};
  assert(!frames->Publish(first, gl.data(), 7));
  assert(!frames->Acquire());
  assert(frames->Publish(first, gl.data(), gl.size()));
  const auto* a = frames->Acquire();
  const auto* another = frames->Acquire();
  assert(a == another && a->width == 1 && a->height == 2);
  assert(a->buffer[0] == 20 && a->buffer[4] == 1);
  assert(frames->Publish(first, gl.data(), gl.size()));
  const auto* b = frames->Acquire();
  assert(frames->Publish(first, gl.data(), gl.size()));
  const auto* c = frames->Acquire();
  assert(a != b && b != c && a != c);
  assert(!frames->Publish(first, gl.data(), gl.size()));
  a->release_callback(a->release_context);
  assert(!frames->Publish(first, gl.data(), gl.size()));
  another->release_callback(another->release_context);
  assert(frames->Publish(first, gl.data(), gl.size()));
  b->release_callback(b->release_context);
  c->release_callback(c->release_context);
  frames->Stop();
  assert(!frames->Acquire() && !frames->Publish(first, gl.data(), gl.size()));
  auto second = frames->Start();
  assert(!frames->Publish(first, gl.data(), gl.size()));

  std::atomic<bool> done{false};
  std::thread producer([&] {
    std::array<uint8_t, 8> changing{};
    for (size_t i = 0; i < 30000; ++i) {
      changing.fill(static_cast<uint8_t>(i));
      frames->Publish(second, changing.data(), changing.size());
    }
    done = true;
  });
  do {
    if (const auto* frame = frames->Acquire()) {
      for (size_t j = 1; j < 8; ++j) assert(frame->buffer[0] == frame->buffer[j]);
      frame->release_callback(frame->release_context);
    }
  } while (!done);
  producer.join();
  const auto* last = frames->Acquire();
  assert(last);
  frames->Stop();
  frames.reset();
  assert(!weak.expired());
  last->release_callback(last->release_context);
  assert(weak.expired());
}
