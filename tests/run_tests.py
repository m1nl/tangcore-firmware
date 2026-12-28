#!/usr/bin/env python3
"""Host tests of production backup, SD and OSD routines with mock I/O."""
from pathlib import Path
import subprocess
import tempfile

root = Path(__file__).resolve().parent.parent
source = (root / 'firmware.c').read_text()
backup = source[source.index('const int GBA_BACKUP_NONE'):source.index('bool gba_bios_loaded')]
backup += source[source.index('// Use bounded paths'):source.index('\n#define CRC16')]
crc = source[source.index('uint16_t gen_crc16('):source.index('\n    return crc;', source.index('uint16_t gen_crc16(')) + len('\n    return crc;\n}')]
spi = (root / 'spi_sd.c').read_text()
# Substitute only the MMIO SPI primitives; retain command/block/write logic.
spi = '#include "sd_test.h"\n' + spi[spi.index('void spi_readblock('):]
picorv32 = (root / 'picorv32.c').read_text()
joy = picorv32[picorv32.index('void joy_get('):picorv32.index('void core_ctrl(')]
with tempfile.TemporaryDirectory(prefix='snestang-firmware-tests-') as build:
    out = Path(build)
    (out / 'backup_under_test.h').write_text(backup + '\n' + crc)
    (out / 'sd_under_test.h').write_text(spi)
    (out / 'joy_under_test.h').write_text(joy)
    for name in ('backup', 'sd', 'disk', 'joy'):
        exe = out / name
        subprocess.run(['gcc', '-std=c11', '-Wall', '-Wextra', '-Werror',
                        '-Wno-unused-parameter', '-I', str(out), '-I', str(root / 'tests'),
                        str(root / 'tests' / f'test_{name}.c'), '-o', str(exe)], check=True)
        subprocess.run([str(exe)], check=True)
