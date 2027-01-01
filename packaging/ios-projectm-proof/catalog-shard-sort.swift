// SPDX-License-Identifier: Apache-2.0
// Independent host ordering of names from the authenticated pinned archive.
// The native product uses Swift String.sorted(); no names or paths are reported.
import Foundation
let data = FileHandle.standardInput.readDataToEndOfFile()
guard data.count <= 512 * 1024,
      let names = try JSONSerialization.jsonObject(with: data) as? [String],
      names.count == 552, Set(names).count == 552 else { fatalError("Invalid pinned name input") }
let output = try JSONSerialization.data(withJSONObject: names.sorted())
FileHandle.standardOutput.write(output)
