"""Export both app themes without modifying animation tracks."""
from pathlib import Path


def export(stem, data):
    heart = stem == "dhikr_heart"
    # End of the supplied heart geometry or start of the generated idle animation.
    end = data.index(bytes.fromhex("1f39e8023b01")) if heart else data.index(b"idle")
    for suffix in ("", "_dark"):
        ink, edge, base = (("ACCAAB", "26392D", "202B24") if suffix else
                           ("41654A", "DFE9DD", "F4F8F1"))
        colors = {
            'FFF3AC': 'FFE9BB', 'FFFBD7': 'FFF6DE', 'F9BD52': 'E9BC66',
            '944527': 'A47842', '412237': ink, 'FF8980': 'FFA697',
            'FF174F': 'EC6B70', 'D30848': 'CC4E56', '72053B': '9F3942',
            'FFBEA0': 'FFC6AD', 'BE235C': 'BA4656', 'FF6183': 'F68A83',
            '16152F': base, '312555': base, '111029': base,
            '141429': ink, 'B7C8FF': edge, '474779': ink,
            'FAFAFF': edge, '909BD6': ink, '353764': ink,
            'A4B8FA': edge, '484572': ink, '09091F': ink,
        } if heart else {
            '202444': ink, 'A8B3DE': edge, 'FFF3A1': 'FFE3A0',
            'F58918': 'D8993B', 'FFEFA1': 'C0DEAD', 'FF941D': '63A368',
        }
        result = bytearray(data)
        # Rive solid colors and gradient stops use property 37/38 and BGRA bytes.
        for i in range(1, end - 4):
            if data[i] not in (37, 38) or data[i+4] != 255:
                continue
            if heart and data[i-1] not in (18, 19):
                continue
            replacement = colors.get(data[i+1:i+4][::-1].hex().upper())
            if replacement:
                result[i+1:i+4] = bytes.fromhex(replacement)[::-1]
        Path(f"app/src/main/res/raw/{stem}{suffix}.riv").write_bytes(result)
