import hashlib
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest
ROOT=Path(__file__).parents[1]
SOURCE=(ROOT/'install.sh').read_text().split('\nread_openwrt_info\nPKG_MANAGER=',1)[0]
SH=shutil.which('sh') or next((str(p) for p in (Path('C:/Program Files/Git/bin/sh.exe'),) if p.is_file()), None)

def run_shell(tmp, tail):
    script=Path(tmp)/'case.sh'
    script.write_text(SOURCE+tail)
    return subprocess.run([SH,script.as_posix()],capture_output=True,text=True)

class InstallerTests(unittest.TestCase):
    def test_checksums(self):
        for line in (ROOT/'checksums.sha256').read_text().splitlines():
            digest,name=line.split()
            self.assertEqual(hashlib.sha256((ROOT/name).read_bytes()).hexdigest(),digest)

    @unittest.skipUnless(SH,'POSIX shell required')
    def test_detects_lua_luci_without_theme_directory(self):
        with tempfile.TemporaryDirectory() as tmp:
            luci=Path(tmp)/'luci'
            (luci/'view').mkdir(parents=True)
            (luci/'template.lua').write_text('')
            tail=f"""
LUA_LUCI_ROOT='{luci.as_posix()}'
have() {{ [ "$1" != ucode ]; }}
legacy_lua_luci
"""
            result=run_shell(tmp,tail)
            self.assertEqual(result.returncode,0,result.stderr)
    @unittest.skipUnless(SH,'POSIX shell required')
    def test_migration_and_apk_version(self):
        for manager,installed,fail,version in [('opkg',1,0,3),('apk',1,0,3),('opkg',0,0,3),('apk',0,0,3),('opkg',1,1,3),('apk',1,1,3),('apk',1,0,2)]:
            with self.subTest(manager=manager,installed=installed,fail=fail,version=version), tempfile.TemporaryDirectory() as tmp:
                # No network, firmware changes or real package-manager calls.
                trace=Path(tmp)/'trace'
                trace_sh=trace.as_posix()
                tmp_sh=Path(tmp).as_posix()
                tail=f"""
TMP_DIR='{tmp_sh}/stage'
PKG_MANAGER={manager}
local_or_download() {{ :; }}
legacy_lua_luci() {{ return 1; }}
embedded_ucode_luci() {{ return 1; }}
opkg() {{
 if [ "$1" = print-architecture ]; then echo 'arch all 1'; return 0; fi
 if [ "$1" = list-installed ]; then
  if [ "$2" = luci-app-argon-config ]; then
   [ {installed} = 1 ] && echo 'luci-app-argon-config - 0.9'
  elif [ "$2" != luci-theme-argon ]; then
   echo "$2 - 1"
  fi
  return 0
 fi
 if [ "$1" = list ]; then return 0; fi
 echo "$*" >> '{trace_sh}'
 case "$*" in *luci-app-argon-config*) [ {fail} = 0 ] ;; *) return 0 ;; esac
}}
apk() {{
 case "$1" in
 --version) echo 'apk-tools {version}.0.0'; return 0 ;;
 info) [ {installed} = 1 ]; return $? ;;
 esac
 echo "$*" >> '{trace_sh}'
 case "$*" in *luci-app-argon-config*) [ {fail} = 0 ] ;; *) return 0 ;; esac
}}
install_with_{manager}
"""
                result=run_shell(tmp,tail)
                log=trace.read_text() if trace.exists() else ''
                if fail or version==2:
                    self.assertNotEqual(result.returncode,0)
                    self.assertNotIn('luci-theme-argon',log)
                else:
                    self.assertEqual(result.returncode,0,result.stderr)
                    self.assertIn('luci-theme-argon',log)
                    if installed:
                        self.assertLess(log.index('luci-app-argon-config'),log.index('luci-theme-argon'))
                    else:
                        self.assertNotIn('luci-app-argon-config',log)

    @unittest.skipUnless(SH,'POSIX shell required')
    def test_embedded_lua_luci_uses_legacy_theme(self):
        with tempfile.TemporaryDirectory() as tmp:
            trace=Path(tmp)/'trace'
            tail=f"""
TMP_DIR='{Path(tmp).as_posix()}/stage'
PKG_MANAGER=opkg
local_or_download() {{ :; }}
legacy_lua_luci() {{ return 0; }}
have() {{ return 0; }}
opkg_package_known() {{ [ "$1" = libc ]; }}
opkg() {{ echo "$*" >> '{trace.as_posix()}'; }}
install_with_opkg
"""
            result=run_shell(tmp,tail)
            self.assertEqual(result.returncode,0,result.stderr)
            self.assertIn('--force-depends install',trace.read_text())
            self.assertIn('2.3.2',result.stdout+result.stderr)

    @unittest.skipUnless(SH,'POSIX shell required')
    def test_missing_modern_dependency_uses_native_feed(self):
        with tempfile.TemporaryDirectory() as tmp:
            trace=Path(tmp)/'trace'
            tail=f"""
TMP_DIR='{Path(tmp).as_posix()}/stage'
PKG_MANAGER=opkg
local_or_download() {{ :; }}
legacy_lua_luci() {{ return 1; }}
embedded_ucode_luci() {{ return 1; }}
opkg() {{
 case "$1" in
  print-architecture) echo 'arch all 1' ;;
  list-installed) [ "$2" != wget-ssl ] && [ "$2" != luci-theme-argon ] && echo "$2 - 1" ;;
  list) [ "$2" = luci-theme-argon ] && echo 'luci-theme-argon - 2.4.8' ;;
  install) echo "$*" >> '{trace.as_posix()}' ;;
 esac
}}
install_with_opkg
"""
            result=run_shell(tmp,tail)
            self.assertEqual(result.returncode,0,result.stderr)
            self.assertEqual(trace.read_text().strip(),'install luci-theme-argon')

    @unittest.skipUnless(SH,'POSIX shell required')
    def test_embedded_ucode_luci_uses_verified_theme(self):
        with tempfile.TemporaryDirectory() as tmp:
            trace=Path(tmp)/'trace'
            tail=f"""
TMP_DIR='{Path(tmp).as_posix()}/stage'
PKG_MANAGER=opkg
local_or_download() {{ :; }}
legacy_lua_luci() {{ return 1; }}
embedded_ucode_luci() {{ return 0; }}
opkg() {{
 case "$1" in
  print-architecture) echo 'arch all 1' ;;
  list-installed) [ "$2" = libc ] && echo 'libc - 1' ;;
  --force-depends) echo "$*" >> '{trace.as_posix()}' ;;
 esac
}}
install_with_opkg
"""
            result=run_shell(tmp,tail)
            self.assertEqual(result.returncode,0,result.stderr)
            self.assertIn('--force-depends install',trace.read_text())
            self.assertIn('3.2.0',trace.read_text())
