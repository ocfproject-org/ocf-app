#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Portable held-source gate; does not claim native browser/Flutter pixels."""
import base64
import hashlib
import importlib.util
import io
import json
import os
from pathlib import Path
import subprocess
import tarfile
import tempfile
import unittest
import zipfile

ROOT=Path(__file__).resolve().parents[2]
HERE=Path(__file__).resolve().parent
spec=importlib.util.spec_from_file_location("sdk_stage", ROOT/"packaging/stage-windows-guided-webview2.py")
SDK=importlib.util.module_from_spec(spec);spec.loader.exec_module(SDK)

class SourceTests(unittest.TestCase):
    def test_sdk_staging_only_reviewed_members_and_hash(self):
        with tempfile.TemporaryDirectory() as d:
            d=Path(d);archive=d/"test.nupkg";out=d/"staged"
            nuspec=f"<package><metadata><id>Microsoft.Web.WebView2</id><version>{SDK.VERSION}</version></metadata></package>"
            with zipfile.ZipFile(archive,"w") as z:
                z.writestr(SDK.NUSPEC,nuspec)
                # Synthetic marker only. This is NOT a real signed NuGet archive.
                z.writestr(".signature.p7s","test fixture not signature")
                for source in SDK.FILES:z.writestr(source,"fixture byte identity "+source)
                z.writestr("LICENSE.txt","fixture attribution")
                z.writestr("build/untrusted-script.ps1","do not extract")
            sha=hashlib.sha256(archive.read_bytes()).hexdigest()
            with self.assertRaises(ValueError):SDK.stage(archive,"0"*64,out)
            self.assertFalse(out.exists())
            receipt=SDK.stage(archive,sha,out)
            self.assertFalse(receipt["distribution_authorized"])
            self.assertFalse(receipt["signature_verified_by_this_script"])
            self.assertEqual(receipt,SDK.stage(archive,sha,out))
            self.assertFalse((out/"build").exists())
            (out/"include/WebView2.h").write_text("tampered")
            with self.assertRaises(ValueError):SDK.stage(archive,sha,out)

    def test_linux_committed_document_startup_keeps_real_ready_gate(self):
        host=(ROOT/"linux/runner/ocf_linux_guided_host.cc").read_text()
        init=host.split("void TryInitialize(){",1)[1].split("void Method(",1)[0]
        self.assertIn("load_event<WEBKIT_LOAD_COMMITTED",init)
        self.assertIn("initialized||init_pending",init)
        self.assertIn("now-last_init_probe<250000",init)
        self.assertIn("typeof window.__ocfDesktopHost?.initialize",init)
        self.assertIn("probe_finished=load_event==WEBKIT_LOAD_FINISHED",init)
        self.assertIn("else if(probe_finished)",init)
        self.assertIn("if(*result){view->initialized=true;view->Resize(view->width,view->height);}",init)
        self.assertIn("else view->Fail(3)",init)
        self.assertIn('method=="ready"&&(!initialized||!seen_frame)',host)
        self.assertIn("Self(p)->TryInitialize();Self(p)->Snapshot()",host)

    def test_linux_bootstrap_size_restores_requested_frame_before_ready(self):
        host=(ROOT/"linux/runner/ocf_linux_guided_host.cc").read_text()
        resize=host.split("void Resize(",1)[1].split("void Visibility(",1)[0]
        self.assertIn("width=w;height=h",resize)
        self.assertIn("if(!initialized)",resize)
        self.assertIn("640.0/w,360.0/h",resize)
        self.assertIn("if(*result){view->initialized=true;view->Resize(view->width,view->height);}",host)
        snapshot=host.split("void Snapshot(){",1)[1].split("void ClearFrame()",1)[0]
        self.assertIn("!seen_frame",snapshot)
        self.assertIn("gtk_widget_get_allocated_width(GTK_WIDGET(web))!=static_cast<int>(width)",snapshot)
        self.assertIn('method=="ready"&&(!initialized||!seen_frame)',host)
        self.assertIn("OCF_GUIDED_HOST_DIMENSIONS",host)

    def test_linux_lifecycle_counters_precede_view_disposal_only_in_proof(self):
        host=(ROOT/"linux/runner/ocf_linux_guided_host.cc").read_text()
        trace=host.split("#ifdef OCF_DESKTOP_GUIDED_HOST_PROOF\n  void TraceLifecycle(",1)[1].split("#endif",1)[0]
        self.assertIn("OCF_GUIDED_HOST_LIFECYCLE",trace)
        self.assertIn("std::to_string(value)",trace)
        self.assertIn("snapshot_attempts",trace)
        self.assertNotIn("document",trace.split("std::string values;",1)[1])
        self.assertNotIn("error->message",trace)
        close=host.split("void Close(){",1)[1].split("void Resize(",1)[0]
        self.assertLess(close.index('TraceLifecycle("close")'),close.index("gtk_widget_destroy"))
        fail=host.split("void Fail(int64_t reason){",1)[1].split("void Close(){",1)[0]
        self.assertLess(fail.index('TraceLifecycle("native-fail")'),fail.index("gtk_widget_hide"))

    def test_windows_json_collection_projection_headers(self):
        # JsonObject::Insert and JsonArray::Append are inherited C++/WinRT
        # collection consume methods. The Data.Json projection alone only
        # supplies their declarations; require the corresponding namespace
        # definitions explicitly in the actual native source.
        source=(ROOT/"windows/runner/guided_desktop_host.cpp").read_text()
        collections="#include <winrt/Windows.Foundation.Collections.h>"
        json_projection="#include <winrt/Windows.Data.Json.h>"
        self.assertTrue(collections in source, 'Missing explicit WinRT collection projection')
        self.assertTrue(json_projection in source, 'Missing explicit WinRT JSON projection')
        self.assertLess(source.index(collections),source.index(json_projection))
        self.assertTrue("o.Insert(" in source)
        self.assertTrue("a.Append(" in source)
        self.assertGreaterEqual(source.count("event.Insert("),2)

    def test_windows_pointer_button_mask_lossless_json_conversion(self):
        source=(ROOT/"windows/runner/guided_desktop_host.cpp").read_text()
        # Preserve the existing validated integer mask and JSON number
        # semantics; no unchecked lossy conversion, string or clamping.
        guard="if(!x||!y||!buttons||!down||*buttons<0||*buttons>7||*down<0||*down>7)return false;"
        conversion='number(L"buttons",static_cast<double>(*down));'
        self.assertTrue(guard in source, "Pointer mask range guard differs")
        self.assertTrue(conversion in source, "Explicit lossless pointer mask conversion missing")
        self.assertLess(source.index(guard),source.index(conversion))
        self.assertTrue('number(L"buttons",*down);' not in source)
        self.assertTrue('auto number=[&](const wchar_t* k,double n){event.Insert(k,wj::JsonValue::CreateNumberValue(n));};' in source)
        # All eight values in the exact guarded domain round-trip as JSON
        # numbers, rather than strings; the hosted MSVC build is separate.
        for mask in range(8):
            self.assertEqual(json.loads(json.dumps(float(mask))),mask)

    def test_windows_guided_registrar_links_supported_plugin_wrapper(self):
        wrapper=(ROOT/"windows/flutter/CMakeLists.txt").read_text()
        runner=(ROOT/"windows/runner/CMakeLists.txt").read_text()
        host=(ROOT/"windows/runner/guided_desktop_host.cpp").read_text()
        window=(ROOT/"windows/runner/flutter_window.cpp").read_text()
        # Flutter's existing plugin wrapper implements the public
        # PluginRegistrar; its app wrapper deliberately omits that source.
        self.assertTrue('list(APPEND CPP_WRAPPER_SOURCES_PLUGIN\n  "plugin_registrar.cc"\n)' in wrapper)
        self.assertTrue("add_library(flutter_wrapper_plugin STATIC\n  ${CPP_WRAPPER_SOURCES_CORE}\n  ${CPP_WRAPPER_SOURCES_PLUGIN}" in wrapper)
        self.assertTrue("add_library(flutter_wrapper_app STATIC\n  ${CPP_WRAPPER_SOURCES_CORE}\n  ${CPP_WRAPPER_SOURCES_APP}" in wrapper)
        ordinary,guided=runner.split("if(OCF_GUIDED_DESKTOP_ENABLED)",1)
        self.assertTrue("target_link_libraries(${BINARY_NAME} PRIVATE flutter flutter_wrapper_app)" in ordinary)
        self.assertTrue("flutter_wrapper_plugin" not in ordinary)
        self.assertTrue("target_link_libraries(${BINARY_NAME} PRIVATE flutter_wrapper_plugin)" in guided,
                        "Guided host must link the supported Flutter plugin registrar wrapper")
        # Preserve the host-owned public wrapper and destruction order, not
        # private engine handles, an ABI shim or manager ownership change.
        self.assertTrue("std::unique_ptr<flutter::PluginRegistrar> registrar;" in host)
        self.assertTrue('engine->GetRegistrarForPlugin("OCFGuidedDesktopHost")' in host)
        self.assertTrue("registrar=std::make_unique<flutter::PluginRegistrar>(plugin)" in host)
        self.assertTrue("registrar->texture_registrar()" in host)
        self.assertTrue("registrar->messenger()" in host)
        destroy=window.split("void FlutterWindow::OnDestroy() {",1)[1].split("LRESULT",1)[0]
        self.assertLess(destroy.index("guided_host_.reset();"),destroy.index("flutter_controller_ = nullptr;"))

    def test_exact_runtime_checkout_bytes(self):
        # Real checkout conversion, not a synthetic LF->CRLF replacement.
        # The immutable reviewed HTML hashes and protocol bytes must not
        # depend on host or recipient Git core.autocrlf settings.
        scenes=("stillwater","stillwater-light-box","stillwater-paths")
        html=[f"android/app/src/stillwater/assets/{s}/index.html" for s in scenes]
        paths=html+["native/guided_desktop/protocol.js"]
        receipts=[f"docs/third-party/{s}/runtime-receipt.json" for s in scenes]
        def git(repo,*args):
            return subprocess.run(["git","-C",str(repo),*args],check=True,
                                  capture_output=True,timeout=60).stdout
        rev=git(ROOT,"rev-parse","HEAD").decode().strip()
        blobs={path:git(ROOT,"show",f"{rev}:{path}") for path in paths}
        for path,receipt in zip(html,receipts):
            expected=json.loads(git(ROOT,"show",f"{rev}:{receipt}"))["runtime_html_sha256"]
            self.assertEqual(hashlib.sha256(blobs[path]).hexdigest(),expected,path)
        for path in paths:
            self.assertEqual(hashlib.sha256((ROOT/path).read_bytes()).hexdigest(),
                             hashlib.sha256(blobs[path]).hexdigest(),path)
        with tempfile.TemporaryDirectory() as d:
            for mode in ("true","false"):
                with self.subTest(core_autocrlf=mode):
                    checkout=Path(d)/mode
                    git(ROOT,"clone","--shared","--no-checkout","--no-tags",
                        "--config",f"core.autocrlf={mode}",str(ROOT),str(checkout))
                    git(checkout,"sparse-checkout","init","--no-cone")
                    git(checkout,"sparse-checkout","set","--no-cone",
                        "/.gitattributes",*["/"+p for p in paths])
                    git(checkout,"checkout","--detach",rev)
                    self.assertEqual(git(checkout,"config","--local","--get","core.autocrlf").decode().strip(),mode)
                    for path in paths:
                        self.assertEqual(git(checkout,"check-attr","text","--",path).decode().strip(),
                                         f"{path}: text: unset")
                        # Hash equality, not a megabyte-scale assertion dump.
                        self.assertEqual(hashlib.sha256((checkout/path).read_bytes()).hexdigest(),
                                         hashlib.sha256(blobs[path]).hexdigest(),path)
                    # The ordinary staged source archive also preserves these
                    # exact members; no full checkout or audio material.
                    raw=git(checkout,"archive","--format=tar",rev,*paths)
                    with tarfile.open(fileobj=io.BytesIO(raw),mode="r:") as archive:
                        for path in paths:
                            self.assertEqual(hashlib.sha256(archive.extractfile(path).read()).hexdigest(),
                                             hashlib.sha256(blobs[path]).hexdigest(),path)

    def test_cmake_matching_proof_markers_and_exact_assets(self):
        with tempfile.TemporaryDirectory() as d:
            d=Path(d);(d/"flutter").mkdir()
            a=base64.b64encode(b"OCF_DESKTOP_GUIDED_HOST_PROOF=true").decode()
            b=base64.b64encode(b"OCF_MAIN_GUIDED_VISUALS=true").decode()
            (d/"flutter/CMakeLists.txt").write_text(f'set(FLUTTER_TOOL_ENVIRONMENT "DART_DEFINES={a},{b}")\n')
            (d/"CMakeLists.txt").write_text(f"""cmake_minimum_required(VERSION 3.13)
project(ocf_guided_asset_fixture LANGUAGES CXX)
add_subdirectory(flutter)
include("{HERE}/assets.cmake")
ocf_guided_desktop_gate("${{CMAKE_CURRENT_SOURCE_DIR}}/flutter")
add_executable(fixture "{HERE}/protocol_test.cpp")
target_compile_features(fixture PRIVATE cxx_std_17)
target_compile_definitions(fixture PRIVATE OCF_DESKTOP_GUIDED_HOST_PROOF)
ocf_guided_desktop_assets(fixture)
ocf_guided_desktop_install("${{CMAKE_INSTALL_PREFIX}}/data")
""")
            env=os.environ.copy();env.pop("OCF_DESKTOP_GUIDED_HOST_PROOF",None)
            def cmake(*args,check=True):
                return subprocess.run(["cmake",*args],env=env,check=check,capture_output=True,text=True)
            self.assertNotEqual(cmake("-S",str(d),"-B",str(d/"reject"),check=False).returncode,0)
            env["OCF_DESKTOP_GUIDED_HOST_PROOF"]="1"
            output=d/"output"
            cmake("-S",str(d),"-B",str(d/"build"),f"-DCMAKE_INSTALL_PREFIX={output}")
            cmake("--build",str(d/"build"),"--parallel","1")
            subprocess.run([str(d/"build/fixture")],check=True,capture_output=True)
            cmake("--install",str(d/"build"))
            for source,target in [("stillwater","stillwater.html"),("stillwater-light-box","light-box.html"),("stillwater-paths","paths.html")]:
                self.assertEqual(
                  (ROOT/"android/app/src/stillwater/assets"/source/"index.html").read_bytes(),
                  (output/"data/ocf_guided"/target).read_bytes())
            self.assertTrue((output/"data/ocf_guided/notices/stillwater-paths/OFL-DM-Sans.txt").is_file())
            # Unmarked rebuild removes only stale proof assets, never user data.
            (d/"flutter/CMakeLists.txt").write_text('set(FLUTTER_TOOL_ENVIRONMENT "")\n')
            env.pop("OCF_DESKTOP_GUIDED_HOST_PROOF")
            (output/"data/independent.fixture").write_text("retain")
            cmake("-S",str(d),"-B",str(d/"ordinary"),f"-DCMAKE_INSTALL_PREFIX={output}")
            cmake("--install",str(d/"ordinary"))
            self.assertFalse((output/"data/ocf_guided").exists())
            self.assertEqual((output/"data/independent.fixture").read_text(),"retain")

    def test_production_cmake_fails_closed_before_native_enable(self):
        with tempfile.TemporaryDirectory() as d:
            d=Path(d);(d/"flutter").mkdir()
            def mark(x):return base64.b64encode(x.encode()).decode()
            proof=mark("OCF_DESKTOP_GUIDED_HOST_PROOF=true")
            prod=mark("OCF_DESKTOP_GUIDED_HOST_PRODUCTION=true")
            main=mark("OCF_MAIN_GUIDED_VISUALS=true")
            (d/"CMakeLists.txt").write_text(f"""cmake_minimum_required(VERSION 3.13)
project(ocf_guided_production_fixture LANGUAGES NONE)
add_subdirectory(flutter)
include("{HERE}/assets.cmake")
ocf_guided_desktop_gate("${{CMAKE_CURRENT_SOURCE_DIR}}/flutter" "github-linux-deb")
""")
            env=os.environ.copy()
            for key in tuple(env):
                if key.startswith("OCF_DESKTOP_GUIDED_") or key.startswith("OCF_DESKTOP_LOCALE_"):
                    env.pop(key)
            def configure(defs,name):
                (d/"flutter/CMakeLists.txt").write_text('set(FLUTTER_TOOL_ENVIRONMENT "DART_DEFINES='+','.join(defs)+'")\n')
                return subprocess.run(["cmake","-S",str(d),"-B",str(d/name)],env=env,capture_output=True,text=True)
            self.assertNotEqual(configure([prod,main],"missing-native").returncode,0)
            env["OCF_DESKTOP_GUIDED_PRODUCTION"]="1"
            result=configure([prod,main],"missing-admission")
            self.assertNotEqual(result.returncode,0)
            self.assertIn("Guided production held",result.stderr)
            env["OCF_DESKTOP_GUIDED_HOST_PROOF"]="1"
            self.assertNotEqual(configure([prod,proof,main],"mixed").returncode,0)
            self.assertNotEqual(configure([proof,main],"mixed-native").returncode,0)

if __name__=="__main__":unittest.main()
