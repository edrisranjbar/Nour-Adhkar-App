"""Adapt the supplied Heart.riv export, keeping its wave tracks and other artboards."""
from home_palette import export
from pathlib import Path
import sys
from streak_flame import RiveWriter

source = Path(sys.argv[1]).read_bytes()
assert source[1391:1396] == b"Level"
assert source[5951:5959] == bytes.fromhex("193356001a350e00")
assert source[6082:6109] == bytes.fromhex("35370548656172740039003e0040003f0041970103003d95010000")
w = RiveWriter()
# Drop only the vertical autoplay keys on Level. Retain the looping horizontal waves.
w.out = bytearray(source[:5951] + source[6022:6082])
for name, y in (("empty", 204), ("full", -200)):
    w.obj("LinearAnimation", animName=name, fps=60, duration=1, loopValue=0)
    w.obj("KeyedObject", objectId=86)
    w.obj("KeyedProperty", propertyKey=14)
    w.obj("KeyFrameDouble", frame=0, interpolationType=1, kfValue=y)
w.obj("StateMachine", animName="Heart")
w.obj("StateMachineNumber", smName="level", numberValue=0)
for layer in ("waves", "fill"):
    w.obj("StateMachineLayer", smName=layer)
    w.obj("EntryState")
    w.obj("StateTransition", stateToId=3)
    w.obj("AnyState")
    w.obj("ExitState")
    if layer == "waves":
        w.obj("AnimationState", animationId=0)
    else:
        w.obj("BlendState1D", blendInputId=0)
        w.obj("BlendAnimation1D", blendAnimationId=1, blendValue=0)
        w.obj("BlendAnimation1D", blendAnimationId=2, blendValue=100)
export("dhikr_heart", w.out + source[6109:])
