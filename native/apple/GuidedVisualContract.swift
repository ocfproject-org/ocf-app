// SPDX-License-Identifier: Apache-2.0
// Data-only contract shared by the qualified Apple hosts. The renderer only
// receives canonical JSON and fixed method names; never a caller-supplied URL
// or JS expression. Mirrors the bounded ordinary Android source protocol.
import Foundation
import CoreFoundation

// Pure monotonic deadline policy for the immutable Apple document. Only
// accepted exact response/document-finish events advance the window once;
// duplicate callbacks cannot renew it. No renderer readiness is conferred.
struct GuidedVisualLoadWindow {
    enum Phase { case presentation, response, finish, initialization, complete, stopped }
    static let presentationSeconds: TimeInterval = 12
    static let responseSeconds: TimeInterval = 12
    static let finishSeconds: TimeInterval = 24
    static let initializationSeconds: TimeInterval = 8
    static let hardSeconds = responseSeconds + finishSeconds + initializationSeconds
    private(set) var phase: Phase = .presentation
    private(set) var deadline: TimeInterval
    let hardDeadline: TimeInterval
    init(now: TimeInterval) {
        deadline = now + Self.presentationSeconds
        hardDeadline = now + Self.hardSeconds
    }
    var active: Bool { phase == .presentation || phase == .response || phase == .finish || phase == .initialization }
    var failureReason: String {
        switch phase {
        case .presentation: return "presentation-deadline"
        case .response: return "response-deadline"
        case .finish: return "finish-deadline"
        case .initialization: return "initialization-deadline"
        case .complete, .stopped: return "other"
        }
    }
    func expired(at now: TimeInterval) -> Bool { active && (now >= deadline || now >= hardDeadline) }
    // The initial request is issued once, only for an attached laid-out view
    // with the independent deny rules installed. No callback renews the hard cap.
    mutating func startNavigation(at now: TimeInterval, rulesReady: Bool, attached: Bool, positiveBounds: Bool) -> Bool {
        guard phase == .presentation, !expired(at: now), rulesReady, attached, positiveBounds else { return false }
        phase = .response; deadline = min(now + Self.responseSeconds, hardDeadline); return true
    }
    mutating func acceptResponse(at now: TimeInterval) -> Bool {
        guard phase == .response, !expired(at: now) else { return false }
        phase = .finish; deadline = min(now + Self.finishSeconds, hardDeadline); return true
    }
    mutating func beginInitialization(at now: TimeInterval) -> Bool {
        // Preserve exact existing didFinish admission even when WebKit does
        // not invoke a separate response-policy callback for its scheme.
        guard (phase == .response || phase == .finish), !expired(at: now) else { return false }
        phase = .initialization; deadline = min(now + Self.initializationSeconds, hardDeadline); return true
    }
    mutating func acceptInitialization(at now: TimeInterval) -> Bool {
        guard phase == .initialization, !expired(at: now) else { return false }
        phase = .complete; return true
    }
    mutating func stop() { phase = .stopped }
}

enum GuidedVisualContract {
    typealias Object = [String: Any]
    static let locales: Set<String> = ["en", "es", "pt", "fr", "zh"]
    static let poses: Set<String> = ["seated", "standing", "supine"]
    static let fields: Set<String> = ["off", "rebal", "sphere"]
    static let systems: Set<String> = ["off", "nerves", "circulation", "muscles-bones", "organs-glands", "combined"]
    static let chakras: Set<String> = ["chakra-root", "chakra-sacral", "chakra-solar-plexus", "chakra-heart", "chakra-throat", "chakra-third-eye", "chakra-crown"]
    static let regions: Set<String> = [
        "all", "body-left-hip", "body-left-knee", "body-left-ankle", "body-left-foot", "body-left-thigh", "body-left-calf",
        "body-left-shoulder", "body-left-elbow", "body-left-wrist", "body-left-palm", "body-left-upper-arm", "body-left-forearm",
        "body-right-hip", "body-right-knee", "body-right-ankle", "body-right-foot", "body-right-thigh", "body-right-calf",
        "body-right-shoulder", "body-right-elbow", "body-right-wrist", "body-right-palm", "body-right-upper-arm", "body-right-forearm",
        "body-brain", "body-brow", "body-jaw", "body-neck", "body-thyroid", "body-sternum", "body-heart", "body-upper-spine",
        "body-mid-spine", "body-lower-spine", "body-navel", "body-pelvis", "body-abdomen", "body-liver", "body-stomach", "body-intestines",
        "body-pituitary", "body-left-lung", "body-left-kidney", "body-left-adrenal", "body-left-temple", "body-left-ear", "body-right-lung",
        "body-right-kidney", "body-right-adrenal", "body-right-temple", "body-right-ear"
    ]
    static let slots = Set(["part.body-comfort", "part.preparation", "part.relaxation", "part.resonant-tuning", "part.energy-ball", "part.focus-ten", "free"] + (1...49).map { "focus.\($0)" })
    static let scenes: Set<String> = ["surf", "beach", "forest", "meadow", "cave", "passage", "falls", "aurora"]
    static let colors: Set<String> = ["natural", "follow", "custom", "rainbow", "red", "orange", "gold", "yellow", "green", "aqua", "blue", "indigo", "violet", "rose", "white"]
    static let designLimit = 16 * 1024 * 1024
    static let inputImageLimit = 12 * 1024 * 1024
    static let mapLimit = 65536
    static func keys(_ object: Object, _ names: Set<String>) -> Bool { Set(object.keys) == names }
    static func choice(_ value: Any?, _ options: Set<String>) -> Bool {
        guard let text = value as? String else { return false }
        return options.contains(text)
    }
    static func bool(_ value: Any?) -> Bool? {
        guard let n = value as? NSNumber, CFGetTypeID(n) == CFBooleanGetTypeID() else { return nil }
        return n.boolValue
    }
    static func number(_ value: Any?, _ min: Double, _ max: Double) -> Double? {
        guard let n = value as? NSNumber, CFGetTypeID(n) != CFBooleanGetTypeID(), n.doubleValue.isFinite,
              (min...max).contains(n.doubleValue) else { return nil }
        return n.doubleValue
    }
    static func int(_ value: Any?, _ min: Int, _ max: Int) -> Int? {
        guard let n = number(value, Double(min), Double(max)), n.rounded(.towardZero) == n else { return nil }
        return Int(n)
    }
    static func hex(_ value: Any?) -> Bool {
        guard let s = value as? String else { return false }
        return s.range(of: #"^#[a-fA-F0-9]{6}$"#, options: .regularExpression) != nil
    }
    static func object(_ value: Any?, limit: Int) -> Object? {
        guard let s = value as? String, s.utf8.count <= limit, let data = s.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data) as? Object else { return nil }
        return object
    }
    static func canonical(_ object: Object) -> String? {
        guard JSONSerialization.isValidJSONObject(object), let data = try? JSONSerialization.data(withJSONObject: object, options: [.sortedKeys]) else { return nil }
        return String(data: data, encoding: .utf8)
    }
    // A JSON string literal: serialize rather than concatenate user values.
    static func quote(_ s: String) -> String? {
        guard let data = try? JSONSerialization.data(withJSONObject: [s]), let wrapped = String(data: data, encoding: .utf8) else { return nil }
        return String(wrapped.dropFirst().dropLast())
            .replacingOccurrences(of: "\u{2028}", with: "\\u2028")
            .replacingOccurrences(of: "\u{2029}", with: "\\u2029")
    }
    static func stillwater(_ raw: Any?, frame: Bool) -> Object? {
        guard let o = object(raw, limit: 8192) else { return nil }
        if !frame {
            guard keys(o, ["pose", "field", "expansion", "chakra", "system", "labels", "overlay", "clockwise", "speed", "tint", "quality", "region"]),
                  choice(o["pose"], poses), choice(o["field"], fields), number(o["expansion"], 0, 1) != nil,
                  choice(o["chakra"], chakras.union(["off", "all"])), choice(o["system"], systems),
                  ["labels", "overlay", "clockwise"].allSatisfy({ bool(o[$0]) != nil }), number(o["speed"], 0.5, 1.5) != nil,
                  choice(o["tint"], ["multi", "white", "lilac", "gold", "blue", "green"]), choice(o["quality"], ["auto", "full", "balanced"]), choice(o["region"], regions) else { return nil }
            return o
        }
        let base: Set<String> = ["position_ms", "pose", "field", "expansion", "overlay", "selected", "system", "labels", "region", "centers", "reducedMotion"]
        let live = base.union(["motion_ms", "playing"])
        guard keys(o, base) || keys(o, live) else { return nil }
        if keys(o, live) && (number(o["motion_ms"], 0, 86400000) == nil || bool(o["playing"]) == nil) { return nil }
        guard number(o["position_ms"], 0, 86400000) != nil, choice(o["pose"], poses), choice(o["field"], fields), number(o["expansion"], 0, 1) != nil,
              ["overlay", "labels", "reducedMotion"].allSatisfy({ bool(o[$0]) != nil }), choice(o["selected"], chakras), choice(o["system"], systems), choice(o["region"], regions),
              let centers = o["centers"] as? [Object], centers.count == 7 else { return nil }
        var seen = Set<String>()
        for c in centers {
            guard keys(c, ["id", "strength", "color", "elapsed_ms"]), let id = c["id"] as? String, chakras.contains(id), seen.insert(id).inserted,
                  number(c["strength"], 0, 1) != nil, number(c["elapsed_ms"], 0, 86400000) != nil, hex(c["color"]) else { return nil }
        }
        return seen == chakras ? o : nil
    }
    static func lessonOptions(_ raw: Any?) -> Object? {
        guard let o = object(raw, limit: 256), keys(o, ["closeup", "hidden", "left", "reduce"]), o.values.allSatisfy({bool($0) != nil}) else { return nil }
        return o
    }
    static func lessonTiming(_ raw: Any?) -> Object? {
        guard let o = object(raw, limit: 2048), keys(o, ["duration", "starts", "resets"]),
              let duration = number(o["duration"], 16, 3600), let starts = o["starts"] as? [Any], starts.count == 16,
              let resets = o["resets"] as? [Any], resets.count == 5,
              starts.allSatisfy({number($0, 0, duration) != nil}), resets.allSatisfy({number($0, 0, duration) != nil}) else { return nil }
        let values = starts.compactMap { number($0, 0, duration) }
        guard values.first == 0, zip(values, values.dropFirst()).allSatisfy({$0.0 < $0.1}) else { return nil }
        for i in 0..<5 {
            guard let reset = number(resets[i], 0, duration), values[6+i] < reset, reset < values[7+i] else { return nil }
        }
        return o
    }
    static func pathsRecipe(_ value: Any?) -> Bool {
        guard let o = value as? Object, keys(o, ["id", "speed", "flow", "light", "hex"]), choice(o["id"], scenes),
              number(o["speed"], 0, 1.6) != nil, number(o["flow"], 0, 1.5) != nil, choice(o["light"], colors), hex(o["hex"]) else { return false }
        return (o["light"] as? String) != "rainbow" || choice(o["id"], ["falls", "passage", "cave", "aurora"])
    }
    static func pathsMap(_ raw: Any?) -> Object? {
        guard let o = object(raw, limit: mapLimit), keys(o, ["version", "last", "duration", "loop", "sway", "reduced", "guide", "resolution", "weights", "pins", "views"]),
              int(o["version"], 1, 1) != nil, choice(o["last"], slots.union(["prep", "journey"])), number(o["duration"], 15, 10800) != nil,
              choice(o["resolution"], ["eco", "normal", "high"]), ["loop", "sway", "reduced", "guide"].allSatisfy({bool(o[$0]) != nil}),
              let weights = o["weights"] as? [Any], weights.count == 6, weights.allSatisfy({int($0, 1, 999) != nil}),
              let pins = o["pins"] as? Object, keys(pins, ["prep", "focus"]), pins.values.allSatisfy({$0 is NSNull || pathsRecipe($0)}),
              let views = o["views"] as? Object, views.keys.allSatisfy({slots.contains($0)}), views.values.allSatisfy({pathsRecipe($0)}) else { return nil }
        return o
    }
    static func pathsFrame(_ raw: Any?) -> (String, Double, Bool)? {
        guard let m = raw as? Object, keys(m, ["slot", "seconds", "running"]), let slot = m["slot"] as? String, slots.contains(slot),
              let seconds = number(m["seconds"], 0, 1e7), let running = bool(m["running"]) else { return nil }
        return (slot, seconds, running)
    }
    static func pathsDocument(_ raw: Any?) -> String? {
        guard let o = object(raw, limit: mapLimit), keys(o, ["schema", "map", "off", "foreground"]), o["schema"] as? String == "ocf-paths-private-v1",
              let map = o["map"] as? Object, pathsMap(canonical(map)) != nil,
              let off = o["off"] as? [String], off.count <= slots.count, Set(off).count == off.count, Set(off).isSubset(of: slots),
              let foreground = o["foreground"] as? Object, Set(foreground.keys).isSubset(of: slots), foreground.values.allSatisfy({choice($0, scenes.union(["off", "saved"]))}) else { return nil }
        return canonical(o)
    }
    static func design(_ raw: Any?, picture: (Any?, Int) -> Bool) -> String? {
        guard let o = object(raw, limit: designLimit), keys(o, ["version", "paint", "catalog", "chosen"]), let version = int(o["version"], 1, 2),
              let p = o["paint"] as? Object, Set(p.keys).isSubset(of: ["shell", "metal", "inside", "grain", "image", "title"]),
              ["shell", "metal", "inside"].allSatisfy({hex(p[$0])}), choice(p["grain"], ["lapis", "wood", "marble", "custom"]),
              let title = p["title"] as? String, title.utf16.count <= 64, picture(p["image"], 1024),
              p["grain"] as? String != "custom" || !(p["image"] as? String ?? "").isEmpty,
              let catalog = o["catalog"] as? [Object], let chosen = o["chosen"] as? [Any] else { return nil }
        var symbols = ["thought","concern","distraction","pain","physical","money","work","stress","fear","time","relationship","memory"]
        if version == 2 { symbols.append("expectations") }
        guard (symbols.count...(symbols.count+12)).contains(catalog.count), chosen.count <= symbols.count else { return nil }
        for (i, item) in catalog.enumerated() {
            var allowed: Set<String> = ["id", "label", "color", "customLabel"]
            if i >= symbols.count { allowed.formUnion(["glyph", "image"]); if version == 2 { allowed.formUnion(["shape", "inscription"]) } }
            guard Set(item.keys).isSubset(of: allowed), item["id"] as? String == (i < symbols.count ? symbols[i] : "personal"),
                  let label = item["label"] as? String, (1...32).contains(label.utf16.count),
                  item["color"] == nil || item["color"] is NSNull || hex(item["color"]),
                  item["customLabel"] == nil || bool(item["customLabel"]) != nil else { return nil }
            if i >= symbols.count {
                guard let glyph = item["glyph"] as? String, glyph.utf16.count <= 4, picture(item["image"], 320) else { return nil }
                if let s = item["shape"] { guard let shape = s as? String, shape.range(of: #"^[a-z][a-z0-9_-]{0,31}$"#, options: .regularExpression) != nil else { return nil } }
                if let v = item["inscription"] { guard let text = v as? String, text.utf16.count <= 32, text.unicodeScalars.allSatisfy({$0.value >= 32}) else { return nil } }
            }
        }
        var seen = Set<Int>()
        for value in chosen { guard let index = int(value, 0, catalog.count-1), seen.insert(index).inserted else { return nil } }
        return canonical(o)
    }
}
