"""Convierte un .mif de Altera (ADDRESS_RADIX=HEX, DATA_RADIX=HEX) a .mem para $readmemh."""
import re, sys
src, dst = sys.argv[1], sys.argv[2]
txt = open(src).read()
depth = int(re.search(r"DEPTH\s*=\s*(\d+)", txt).group(1))
mem = [0] * depth
body = txt.split("CONTENT BEGIN")[1].split("END;")[0]
n = 0
for line in body.split(";"):
    line = line.strip()
    if not line:
        continue
    a, d = line.split(":")
    assert "[" not in a, "rangos no soportados"
    a = int(a, 16)
    for i, b in enumerate(d.split()):
        mem[a + i] = int(b, 16); n += 1
open(dst, "w").write("\n".join(f"{b:02X}" for b in mem) + "\n")
print(f"{n} bytes definidos de {depth}")
