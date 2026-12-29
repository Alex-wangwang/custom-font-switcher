import struct
import tempfile
import unittest
from pathlib import Path

from shell_support import ROOT, posix, run_shell, write


def font(path, upem, asc, desc, bottom, top):
    """A synthetic SFNT metric-table fixture; no glyphs or third-party font data."""
    head, hhea, os2 = bytearray(54), bytearray(36), bytearray(78)
    struct.pack_into('>H', head, 18, upem)
    struct.pack_into('>h', head, 38, bottom)
    struct.pack_into('>h', head, 42, top)
    struct.pack_into('>hhh', hhea, 4, asc, desc, 0)
    struct.pack_into('>H', os2, 62, 128)
    struct.pack_into('>hhhHH', os2, 68, asc, desc, 0, asc, -desc)
    tables = [(b'head', head), (b'hhea', hhea), (b'OS/2', os2)]
    directory, payload, offset = bytearray(), bytearray(), 12 + len(tables) * 16
    for name, data in tables:
        directory.extend(struct.pack('>4sIII', name, 0, offset, len(data)))
        payload.extend(data)
        offset += len(data)
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(struct.pack('>IHHHH', 0x10000, len(tables), 0, 0, 0) + directory + payload)


class MetricsIntegration(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix='cfs-metrics-')
        self.addCleanup(self.temp.cleanup)
        self.base = Path(self.temp.name)
        self.library = self.base / 'fonts'
        font(self.library / 'sample.ttf', 2000, 1500, -500, -600, 1600)
        font(self.base / 'stock/system/fonts/MiSansVF.ttf', 1000, 800, -200, -282, 1044)
        font(self.base / 'stock/system/fonts/MitypeVF.ttf', 1000, 750, -180, -200, 801)
        write(self.base / 'stock/system/etc/fonts.xml', '<familyset><family name="sans-serif"><font weight="400">MiSansVF.ttf</font></family></familyset>\n')
        write(self.base / 'module/active_font', 'none\n')
        self.environment = {'TEST_ROOT': posix(self.base), 'TEST_SOURCE': posix(ROOT / 'module')}

    def execute(self, body):
        return run_shell('''set -eu
export LIB="$TEST_ROOT/fonts" FSROOT="$TEST_ROOT/stock" MODDIR="$TEST_ROOT/module"
getprop() { printf 'fixture-build'; }
cfg_get() { if [ "$1" = metrics_align ]; then printf '%s' "${TEST_ALIGN:-1}"; else printf '%s' "${2:-}"; fi; }
. "$TEST_SOURCE/metricsfix.sh"
''' + body, self.environment).stdout.strip()

    def test_capture_includes_status_bar_font_outside_default_family(self):
        self.execute('mf_capture_targets\n')
        targets = (self.library / '.metrics/targets').read_text()
        self.assertIn('MiSansVF.ttf', targets)
        self.assertIn('MitypeVF.ttf', targets)
        self.assertIn('|-200|801', targets)

    def test_rewritten_plan_scales_head_and_line_metrics(self):
        result = self.execute('''mf_capture_targets
printf 'main system/fonts/MitypeVF.ttf\n' > "$TEST_ROOT/plan"
mf_rewrite_plan sample "$TEST_ROOT/plan"
variant=$(awk '{print $3}' "$TEST_ROOT/plan")
[ -s "$variant" ]
mf_read_metrics "$variant"
''')
        self.assertEqual(result, '2000|1500|-360|0|1500|-360|0|1500|360|1|-400|1602')
        self.assertEqual(self.execute('mf_read_metrics "$LIB/sample.ttf"'),
                         '2000|1500|-500|0|1500|-500|0|1500|500|1|-600|1600')

    def test_combined_font_uses_source_for_slot_role(self):
        font(self.library / 'latin.ttf', 1000, 600, -300, -400, 900)
        result = self.execute('''font_for_role() { printf latin; }
mf_capture_targets
printf 'latin system/fonts/MitypeVF.ttf\n' > "$TEST_ROOT/plan"
mf_rewrite_plan sample+latin "$TEST_ROOT/plan"
variant=$(awk '{print $3}' "$TEST_ROOT/plan")
mf_read_metrics "$variant"
''')
        self.assertEqual(result, '1000|750|-180|0|750|-180|0|750|180|1|-200|801')

    def test_disabled_alignment_preserves_original_plan(self):
        self.environment['TEST_ALIGN'] = '0'
        self.execute('''printf 'main system/fonts/MitypeVF.ttf\n' > "$TEST_ROOT/plan"
mf_capture_targets
mf_rewrite_plan sample "$TEST_ROOT/plan"
''')
        self.assertEqual((self.base / 'plan').read_text(), 'main system/fonts/MitypeVF.ttf\n')
        self.assertFalse((self.library / '.metrics').exists())

    def test_existing_raw_overlay_does_not_replace_stock_cache(self):
        self.execute('mf_capture_targets')
        targets = self.library / '.metrics/targets'
        previous = targets.read_bytes()
        (self.base / 'stock/system/fonts/MitypeVF.ttf').write_bytes((self.library / 'sample.ttf').read_bytes())
        write(self.base / 'module/active_font', 'sample\n')
        self.execute('if mf_capture_targets; then exit 10; fi')
        self.assertEqual(targets.read_bytes(), previous)

    def test_plan_preview_does_not_generate_variants(self):
        self.execute('''mf_capture_targets
printf 'main system/fonts/MitypeVF.ttf\n' > "$TEST_ROOT/plan"
MF_SKIP_VARIANTS=1
mf_rewrite_plan sample "$TEST_ROOT/plan"
''')
        self.assertEqual((self.base / 'plan').read_text(), 'main system/fonts/MitypeVF.ttf\n')
        self.assertEqual(list((self.library / '.metrics').glob('*.ttf')), [])
