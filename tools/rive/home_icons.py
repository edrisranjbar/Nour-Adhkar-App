"""Generate matching animated home bar icons. Run from the project root."""
from home_palette import export
from streak_flame import Artboard, RiveWriter, argb, detached

NAVY = "202444"
EDGE = "A8B3DE"
GOLD = ("FFF3A1", "F58918")
WHITE = "FFFFFF"


def build(name):
    bell = name == "Bell"
    ab = Artboard(name, 100, 100)
    pivot = 20 if bell else 50
    root = ab.add("Node", "pivot", x=50, y=pivot)
    body = ab.add("Node", "body", parent=root, x=-50, y=-pivot)

    def shape(label, color, x, y, w=0, h=0, points=None, scale=1):
        node = ab.add("Shape", label, parent=body, x=x, y=y, scaleX=scale, scaleY=scale)
        if points:
            path = ab.add("PointsPath", parent=node, isClosed=True)
            for pt in points:
                pos = (pt[0]-x, pt[1]-y)
                handles = [(pt[i]-x, pt[i+1]-y) for i in (2,4)] if len(pt)==6 else [pos,pos]
                ab.add("CubicDetachedVertex", parent=path, **detached(pos,*handles))
        else:
            ab.add("Ellipse", parent=node, ellipseWidth=w, ellipseHeight=h)
        fill = ab.add("Fill", parent=node)
        if isinstance(color, tuple):
            g = ab.add("LinearGradient", parent=fill, gStartX=0, gStartY=-h/2, gEndX=0, gEndY=h/2, gOpacity=1)
            for i,c in enumerate(color):
                ab.add("GradientStop", parent=g, stopColor=argb(c), stopPosition=i)
        else:
            ab.add("SolidColor", parent=fill, colorValue=argb(color))
        return node

    def outlined(label, points, y, height, color):
        for suffix, paint, size in [("",color,0.87),(" Ink",NAVY,1),(" Edge",EDGE,1.05)]:
            shape(label+suffix,paint,50,y,h=height,points=points,scale=size)

    def jewel(x,y,w,h):
        shape("Glint",WHITE,x-w*.14,y-h*.16,w*.23,h*.22)
        shape("Gold",GOLD,x,y,w*.76,h*.76)
        shape("Rim",NAVY,x,y,w,h)
        shape("Edge",EDGE,x,y,w+2,h+2)

    star = shape("Spark",WHITE,65,34,points=[(65,24),(67,32),(74,34),(67,36),(65,44),(63,36),(56,34),(63,32)])
    if bell:
        shape("Reflection",WHITE,50,45,points=[(32,48,32,51,32,38),(46,28,37,29,49,28),(45,32,48,31,38,34),(36,48,36,41,35,51)])
        outlined("Bell",[(50,19,19,19,81,19),(76,51,76,43,76,63),(85,70,85,65,85,79),(15,70,15,79,15,65),(24,51,24,63,24,43)],48,56,("FFEFA1","FF941D"))
        jewel(50,76,23,22)
        jewel(50,18,17,18)
    else:
        shape("Reflection",WHITE,50,40,points=[(30,26),(35,26),(40,47,35,40,31,43)])
        outlined("Cup",[(21,18),(79,18),(50,66,79,62,21,62)],41,48,GOLD)
        for x in (24,76):
            shape("Handle opening",NAVY,x,37,14,18)
            shape("Handle",GOLD,x,37,23,27)
            shape("Outline",NAVY,x,37,30,34)
            shape("Edge",EDGE,x,37,32,36)
        outlined("Base",[(28,86),(31,76),(42,73),(44,58),(56,58),(58,73),(69,76),(72,86)],73,28,GOLD)

    w=RiveWriter()
    w.obj("Backboard")
    for kind,props in ab.components:
        w.obj(kind,**props)
    w.obj("LinearAnimation",animName="idle",fps=60,duration=360,loopValue=1)
    def track(node, prop, frames):
        w.obj("KeyedObject",objectId=node)
        w.obj("KeyedProperty",propertyKey=prop)
        for frame,value in frames:
            w.obj("KeyFrameDouble",frame=frame,interpolationType=1,kfValue=value)
    if bell:
        track(root,15,[(0,0),(8,-.19),(21,.17),(32,-.1),(41,.05),(49,0),(360,0)])
    else:
        track(root,14,[(0,50),(88,50),(96,52),(108,43),(119,51),(125,50),(360,50)])
    track(star,18,[(0,0),(95,0),(108,1),(125,0),(360,0)])
    w.obj("StateMachine",animName=name)
    w.obj("StateMachineLayer",smName="motion")
    w.obj("EntryState")
    w.obj("StateTransition",stateToId=3)
    w.obj("AnyState")
    w.obj("ExitState")
    w.obj("AnimationState",animationId=0)
    export("home_"+name.lower(), w.out)


if __name__ == "__main__":
    for icon in ("Bell","Trophy"):
        build(icon)
