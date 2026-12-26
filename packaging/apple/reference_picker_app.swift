// SPDX-License-Identifier: Apache-2.0
// Disposable UIKit comparison app; not OCF and not a product capability.
import UIKit
import UniformTypeIdentifiers
import CryptoKit

@main
final class ReferencePickerApp: UIResponder, UIApplicationDelegate, UIDocumentPickerDelegate {
    var window: UIWindow?
    private let controller = UIViewController()
    private let result = UILabel()
    private let button = UIButton(type: .system)
    private let expectedName = "OCFQA24s.wav"
    private let expectedSHA = "__REFERENCE_FIXTURE_SHA__"

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        controller.view.backgroundColor = .systemBackground
        result.text = "Reference ready"
        result.numberOfLines = 0
        result.isAccessibilityElement = true
        result.accessibilityIdentifier = "referenceResult"
        button.setTitle("Choose WAV fixture", for: .normal)
        button.accessibilityIdentifier = "referenceChoose"
        button.addTarget(self, action: #selector(choose), for: .touchUpInside)
        let stack = UIStackView(arrangedSubviews: [button,result])
        stack.axis = .vertical
        stack.spacing = 24
        stack.translatesAutoresizingMaskIntoConstraints = false
        controller.view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo:controller.view.safeAreaLayoutGuide.leadingAnchor, constant:24),
            stack.trailingAnchor.constraint(equalTo:controller.view.safeAreaLayoutGuide.trailingAnchor, constant:-24),
            stack.centerYAnchor.constraint(equalTo:controller.view.safeAreaLayoutGuide.centerYAnchor),
        ])
        let window = UIWindow(frame:UIScreen.main.bounds)
        window.rootViewController = controller
        window.makeKeyAndVisible()
        self.window = window
        return true
    }

    @objc private func choose() {
        // Exact same type filter and open-in-place mode as OCF's native code.
        let extensions = ["wav","flac","mp3"]
        let types = extensions.compactMap { UTType(filenameExtension:$0) }
        guard types.count == extensions.count else { result.text = "Reference type error"; return }
        let picker = UIDocumentPickerViewController(forOpeningContentTypes:types, asCopy:false)
        picker.allowsMultipleSelection = false
        picker.delegate = self
        result.text = "Reference waiting"
        controller.present(picker,animated:true)
    }

    func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
        result.text = "Reference cancel delegate"
    }

    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls:[URL]) {
        result.text = "Reference selected delegate"
        guard urls.count == 1, let selected = urls.first, selected.isFileURL,
              selected.lastPathComponent == expectedName else {
            result.text = "Reference unexpected selection"; return
        }
        DispatchQueue.global(qos:.userInitiated).async {
            let scoped = selected.startAccessingSecurityScopedResource()
            defer { if scoped { selected.stopAccessingSecurityScopedResource() } }
            // Read the exact selected URL only, only within the picker grant.
            // No persistent copy, no broad bookmark, no source mutation.
            var error: NSError?
            var verified = false
            NSFileCoordinator().coordinate(readingItemAt:selected,options:[],error:&error) { readable in
                do {
                    let values=try readable.resourceValues(forKeys:[.isRegularFileKey,.isSymbolicLinkKey,.fileSizeKey])
                    guard values.isRegularFile==true, values.isSymbolicLink==false,
                          let count=values.fileSize,count>0,count<=8*1024*1024 else{return}
                    let handle=try FileHandle(forReadingFrom:readable)
                    defer {try? handle.close()}
                    var hash=SHA256()
                    var bytes=0
                    while let slice=try handle.read(upToCount:128*1024),!slice.isEmpty {
                        bytes+=slice.count
                        guard bytes<=count else{return}
                        hash.update(data:slice)
                    }
                    let digest=hash.finalize().map{String(format:"%02x",$0)}.joined()
                    verified=bytes==count && digest==self.expectedSHA
                }catch{verified=false}
            }
            DispatchQueue.main.async {
                if error==nil && verified {
                    self.result.text = scoped ? "Reference selected SHA verified with scope" : "Reference selected SHA verified without additional scope"
                }else{
                    self.result.text = "Reference selected delegate read failed"
                }
            }
        }
    }
}
