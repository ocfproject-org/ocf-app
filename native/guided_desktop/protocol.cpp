// SPDX-License-Identifier: Apache-2.0
#include "protocol.h"
#include <algorithm>
#include <initializer_list>

namespace ocf::guided {
namespace {
bool In(std::string_view s, std::initializer_list<std::string_view> list) {
  return std::find(list.begin(), list.end(), s) != list.end();
}
std::optional<std::string> JsonExpression(std::string_view data) {
  if (data.empty() || data.size() > kMaxCommand) return std::nullopt;
  static constexpr char digits[] = "0123456789abcdef";
  std::string hex;
  hex.reserve(data.size() * 2);
  for (unsigned char c : data) {
    hex += digits[c >> 4];
    hex += digits[c & 15];
  }
  return "JSON.parse(new TextDecoder('utf-8',{fatal:true}).decode(Uint8Array.from('" +
      hex + "'.match(/../g),x=>parseInt(x,16))))";
}
}  // namespace
std::optional<Scene> ParseScene(std::string_view v) {
  if (v == "org.ocfproject.ocf.labs/stillwater") return Scene::kModel;
  if (v == "org.ocfproject.ocf.labs/light-and-box") return Scene::kBox;
  if (v == "org.ocfproject.ocf.labs/paths") return Scene::kPaths;
  return std::nullopt;
}
std::string_view AssetName(Scene s) {
  switch (s) {
    case Scene::kModel: return "stillwater.html";
    case Scene::kBox: return "light-box.html";
    case Scene::kPaths: return "paths.html";
  }
  return {};
}
bool IsCommand(Scene s, std::string_view m) {
  if (In(m, {"ready", "pause", "suspend", "resume"})) return true;
#ifdef OCF_DESKTOP_GUIDED_HOST_PROOF
  if (In(m, {"proofOfflineStart", "proofOfflineResult"})) return true;
#endif
  if (s == Scene::kModel)
    return In(m, {"appearance", "frame", "presentationFullscreen",
        "lessonPosition", "lessonTiming", "lessonOptions", "lessonGuided",
        "lessonReducedMotion", "snapshot", "status", "manual", "hide"});
  if (s == Scene::kPaths) return In(m, {"setMap", "sync", "state", "resetCamera"});
  return In(m, {"status", "duration", "position", "loop", "motion",
      "presentationFullscreen", "step", "focus", "play", "resetCamera",
      "takeRequest", "snapshotDesign", "designChunk", "clearSnapshot",
      "receiveStart", "receiveChunk", "receiveFinish", "receiveResult",
      "operationDone"});
}
std::optional<std::string> InitializeScript(std::string_view json) {
  auto args = JsonExpression(json);
  if (!args) return std::nullopt;
  return "window.__ocfDesktopHost.initialize(" + *args + ")";
}
std::optional<std::string> CommandScript(Scene s, std::string_view method,
                                         std::string_view json) {
  if (!IsCommand(s, method)) return std::nullopt;
  auto args = JsonExpression(json);
  if (!args) return std::nullopt;
  return "window.__ocfDesktopHost.invoke('" + std::string(method) + "'," +
      *args + ")";
}
std::optional<std::string> AssembleDocument(std::string_view html,
                                            std::string_view bridge) {
  if (html.empty() || html.size() > kMaxDocument || bridge.empty() ||
      bridge.size() > kMaxCommand || bridge.find("</script") != std::string_view::npos)
    return std::nullopt;
  const auto head = html.find("<head>");
  const auto body = html.rfind("</body>");
  if (head == std::string_view::npos || body == std::string_view::npos ||
      head + 6 >= body) return std::nullopt;
  std::string document;
  document.reserve(html.size() + bridge.size() + kCsp.size() + 128);
  document.append(html.substr(0, head + 6));
  document += "\n<meta http-equiv=\"Content-Security-Policy\" content=\"";
  document.append(kCsp); document += "\">\n";
  document.append(html.substr(head + 6, body - head - 6));
  document += "\n<script>\n"; document.append(bridge); document += "\n</script>\n";
  document.append(html.substr(body));
  return document;
}
}  // namespace ocf::guided
