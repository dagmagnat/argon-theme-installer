import hashlib
import os
from pathlib import Path
import subprocess
import tempfile
import unittest
ROOT=Path(__file__).parents[1]
SOURCE=(ROOT/'install.sh').read_text().split('\nread_openwrt_info\nPKG_MANAGER=',1)[0]

class InstallerTests(unittest.TestCase):
    def test_checksums(self):
        for line in (ROOT/'checksums.sha256').read_text().splitlines():
            digest,name=line.split()
            self.assertEqual(hashlib.sha256((ROOT/name).read_bytes()).hexdigest(),digest)
    @unittest.skipUnless(os.name=='posix','POSIX shell required')
    def test_migration_and_apk_version(self):
        for manager,installed,fail,version in [('opkg',1,0,3),('apk',1,0,3),('opkg',0,0,3),('apk',0,0,3),('opkg',1,1,3),('apk',1,1,3),('apk',1,0,2)]:
            with self.subTest(manager=manager,installed=installed,fail=fail,version=version), tempfile.TemporaryDirectory() as tmp:
                # No network, firmware changes or real package-manager calls.
                trace=Path(tmp)/'trace'
                tail=f"""
TMP_DIR='{tmp}/stage'
PKG_MANAGER={manager}
local_or_download() {{ :; }}
opkg() {{
 if [ "$1" = list-installed ]; then
  [ {installed} = 1 ] && echo 'luci-app-argon-config - 0.9'
  return 0
 fi
 echo "$*" >> '{trace}'
 case "$*" in *luci-app-argon-config*) [ {fail} = 0 ] ;; *) return 0 ;; esac
}}
apk() {{
 case "$1" in
 --version) echo 'apk-tools {version}.0.0'; return 0 ;;
 info) [ {installed} = 1 ]; return $? ;;
 esac
 echo "$*" >> '{trace}'
 case "$*" in *luci-app-argon-config*) [ {fail} = 0 ] ;; *) return 0 ;; esac
}}
install_with_{manager}
"""
                result=subprocess.run(['sh','-c',SOURCE+tail],capture_output=True,text=True)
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
