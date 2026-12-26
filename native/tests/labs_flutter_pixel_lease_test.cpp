// SPDX-License-Identifier: Apache-2.0
// ABI ownership fixture only; never a fake ProjectM renderer or admitted GPU.
#include "../visualizer_candidate/flutter_pixel_lease.hpp"
#include <cassert>
#include <iostream>
#include <vector>

struct TestFrame{struct{uint32_t width,height;}extent;std::vector<uint8_t>rgba;};
int main(){
  using ocf::labs::candidate::PixelLeasePool;
  PixelLeasePool pool;
  auto frame=std::make_shared<const TestFrame>(TestFrame{{1,2},{1,2,3,255,4,5,6,255}});
  std::weak_ptr<const TestFrame> weak=frame;
  const auto* a=pool.Acquire(frame);const auto* b=pool.Acquire(frame);const auto* c=pool.Acquire(frame);
  if(!a||!b||!c||pool.Outstanding()!=3||pool.Acquire(frame))return 1;
  if(a->width!=1||a->height!=2||a->buffer[4]!=4)return 2;
  frame.reset();if(weak.expired())return 3;
  a->release_callback(a->release_context);if(pool.Outstanding()!=2||weak.expired())return 4;
  b->release_callback(b->release_context);c->release_callback(c->release_context);
  if(pool.Outstanding()!=0||!weak.expired())return 5;
  auto malformed=std::make_shared<const TestFrame>(TestFrame{{1,2},{1}});
  if(pool.Acquire(malformed)||pool.Outstanding()!=0)return 6;
  // An actual Flutter release may arrive after bridge owner teardown. The
  // lease retains the count and frame until that callback independently.
  const FlutterDesktopPixelBuffer* late=nullptr;std::weak_ptr<const TestFrame> late_weak;
  {PixelLeasePool departing;auto next=std::make_shared<const TestFrame>(TestFrame{{1,1},{9,8,7,255}});late_weak=next;late=departing.Acquire(next);}
  if(!late||late_weak.expired()||late->buffer[0]!=9)return 7;
  late->release_callback(late->release_context);if(!late_weak.expired())return 8;
  std::cout<<"FLUTTER_PINNED_PIXEL_LEASE_CONTRACT_PASS ownership-only no renderer\n";
}
