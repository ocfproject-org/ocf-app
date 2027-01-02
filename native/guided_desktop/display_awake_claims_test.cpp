// SPDX-License-Identifier: Apache-2.0
#include "display_awake_claims.h"
#include <cassert>
int main() {
  ocf::guided::DisplayAwakeClaims claims;
  assert(!claims.Desired());assert(!claims.Set(0,true));assert(claims.Set(1,true));assert(!claims.Desired());
  claims.SetForeground(true);assert(claims.Desired());assert(claims.Set(2,true));assert(claims.Set(1,false));assert(claims.Desired());
  claims.SetForeground(false);assert(!claims.Desired());claims.SetForeground(true);assert(claims.Desired());
  assert(claims.Set(2,false));assert(!claims.Desired());assert(claims.Set(4,true));claims.Clear();assert(!claims.Desired());
  claims.SetForeground(true);assert(!claims.Desired());
}
