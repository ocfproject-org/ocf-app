#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Real Android Java and native OpenSSL envelopes in both directions; synthetic data only."""
from pathlib import Path
import subprocess
import tempfile

HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
JAVA=ROOT/'android/app/src/githubPreview/java/org/ocfproject/ocf/preview/PortableSourceBackupCipher.java'
CPP=r'''#include "portable_backup_cipher.h"
#include <fstream>
#include <iterator>
#include <cassert>
using namespace ocf::audio_sources;
int main(int argc,char**argv){
 const Bytes data={0,35,2,255,0};const std::string password="synthetic-fixture-\xe2\x82\xac-\xf0\x9f\x94\x91";
 assert(argc==3);if(std::string(argv[1])=="seal"){
  auto envelope=seal_backup(data,password);std::ofstream output(argv[2],std::ios::binary);output.write(reinterpret_cast<const char*>(envelope.data()),envelope.size());
 }else{std::ifstream input(argv[2],std::ios::binary);Bytes envelope((std::istreambuf_iterator<char>(input)),{});assert(open_backup(envelope,password)==data);}}
'''
JAVA_DRIVER='''import org.ocfproject.ocf.preview.PortableSourceBackupCipher;
import java.nio.file.*;import java.util.*;
public class Interop {
 public static void main(String[] args) throws Exception {
  byte[] payload={0,35,2,(byte)255,0};char[] password="synthetic-fixture-€-🔑".toCharArray();
  if(args[0].equals("seal")) Files.write(Path.of(args[1]),PortableSourceBackupCipher.seal(payload,password));
  else if(!Arrays.equals(payload,PortableSourceBackupCipher.open(Files.readAllBytes(Path.of(args[1])),password))) throw new AssertionError();
 }
}'''
def main():
    with tempfile.TemporaryDirectory(prefix='ocf-source-interop-') as tmp:
        work=Path(tmp);(work/'Interop.java').write_text(JAVA_DRIVER);(work/'test.cpp').write_text(CPP)
        subprocess.run(['javac','-encoding','UTF-8','-d',tmp,str(JAVA),str(work/'Interop.java')],check=True)
        binary=work/'interop';subprocess.run(['g++','-std=c++17','-Wall','-Wextra','-Werror','-I',str(HERE),str(HERE/'portable_backup_cipher.cpp'),str(work/'test.cpp'),'-lcrypto','-o',str(binary)],check=True)
        envelope=work/'synthetic.envelope'
        subprocess.run(['java','-cp',tmp,'Interop','seal',str(envelope)],check=True)
        subprocess.run([str(binary),'open',str(envelope)],check=True)
        subprocess.run([str(binary),'seal',str(envelope)],check=True)
        subprocess.run(['java','-cp',tmp,'Interop','open',str(envelope)],check=True)
        print('Android/native OpenSSL portable backup interop passed')
if __name__=='__main__':main()
