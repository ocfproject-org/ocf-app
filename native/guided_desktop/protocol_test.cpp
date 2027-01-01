// SPDX-License-Identifier: Apache-2.0
#include "protocol.h"
#include <cassert>
#include <iostream>
using namespace ocf::guided;
int main() {
  const auto model = ParseScene("org.ocfproject.ocf.labs/stillwater");
  assert(model && AssetName(*model) == "stillwater.html");
#ifdef OCF_DESKTOP_GUIDED_HOST_PROOF
  assert(CommandScript(*model, "proofOfflineStart", "null"));
  assert(CommandScript(*model, "proofOfflineResult", "null"));
#else
  assert(!CommandScript(*model, "proofOfflineStart", "null"));
  assert(!CommandScript(*model, "proofOfflineResult", "null"));
#endif
  assert(!ParseScene("file:///secret"));
  assert(!CommandScript(*model, "eval", "\"alert(1)\""));
  assert(!CommandScript(*model, "frame');alert(1);//", "null"));
  assert(!CommandScript(*model, "receiveChunk", "\"payload\""));
  auto command = CommandScript(*model, "frame", "\"');alert(1);//\u2028\"");
  assert(command && command->find("alert") == std::string::npos);
  assert(command->find("window.__ocfDesktopHost.invoke('frame',") == 0);
  assert(!CommandScript(*model, "frame", std::string(kMaxCommand + 1, 'x')));
  assert(!InitializeScript(""));
  assert(InitializeScript("{}"));
  const auto doc = AssembleDocument("<html><head></head><body>viewer</body></html>", "window.test=1;");
  assert(doc && doc->find(kCsp) != std::string::npos);
  assert(doc->find("<body>viewer\n<script>") != std::string::npos);
  assert(!AssembleDocument("<head>not a viewer", "x"));
  assert(!AssembleDocument("<head><body></body>", "</script>"));
  std::cout << "desktop guided protocol: pass\n";
}
