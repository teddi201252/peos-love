#!/usr/bin/env python3
"""make test-love-pad (docs/gamepad-plan.md, phase 5): the log of the LÖVE
test game tests/lovepads with the kernel's pretend controller (padfake=1).

The controller must come to love.joystick as a gamepad that vibrates, its
first vibration (0xFACE) must reach the pretend controller, and the script
it then plays must come out as LÖVE's gamepad events: A down and up, the
left stick to the right (10000 of 32767) and back, B down and up, the left
trigger all the way and let go, the controller gone, the controller back.
Then a vibration of 0x6000 asked with setVibration reaches the controller
and stops. Exit 1 with what is missing.

    lovepads_check.py debug.log
"""
import re
import sys


def main() -> int:
    if len(sys.argv) != 2:
        print("usage: lovepads_check.py <debug.log>", file=sys.stderr)
        return 2
    text = open(sys.argv[1], "rb").read().decode("utf-8", "replace")
    # App lines may carry the window's title in front ("[LÖVE pads] lovepads: ...").
    lines = [re.sub(r"^\[[^\]]*\] ", "", ln.strip()) for ln in text.splitlines()]

    def find(pat, start=0):
        rx = re.compile(pat)
        return next((i for i in range(start, len(lines)) if rx.search(lines[i])), None)

    missing = []
    came_pat = r'lovepads: pad \d+ came: "PeOS pretend controller", gamepad yes, vibration yes'
    came = find(came_pat)
    if came is None:
        missing.append("the controller comes as a gamepad that vibrates")
        came = 0
    if find(r"lovepads: pad \d+ at rest: a no, leftx 0\.000, triggerleft 0\.000", came) is None:
        missing.append("the controller at rest when it comes (isGamepadDown, getGamepadAxis)")
    if find(r"lovepads: pad \d+: vibration 0xFACE asked \(true\)", came) is None:
        missing.append("setVibration taken")
    face = find(r"fake: script asked", came)
    if face is None:
        missing.append("the first vibration (0xFACE) reaches the pretend controller")
        face = came
    went = find(r"lovepads: pad \d+ went", face)
    if went is None:
        missing.append("the controller gone")
        went = len(lines)
    # Between the vibration and the controller going, each after the one it
    # follows. Within one record SDL gives the axes before the buttons, and
    # the kernel may merge the stick into A's record: so the stick and the
    # trigger are ordered only against what they follow.
    def after(what, pat, start):
        i = find(pat, start) if start is not None else None
        if i is None or i > went:
            missing.append(what)
            return None
        return i
    a_down = after("A down", r"lovepads: pad \d+ a down", face)
    after("A up, after A down", r"lovepads: pad \d+ a up", a_down)
    b_down = after("B down, after A down", r"lovepads: pad \d+ b down", a_down)
    after("B up, after B down", r"lovepads: pad \d+ b up", b_down)
    stick = after("the left stick to the right", r"lovepads: pad \d+ leftx 0\.305", face)
    after("the stick back to the centre, after", r"lovepads: pad \d+ leftx 0\.000", stick)
    trig = after("the left trigger all the way", r"lovepads: pad \d+ triggerleft 1\.000", face)
    after("the left trigger let go, after", r"lovepads: pad \d+ triggerleft 0\.000", trig)
    if len(re.findall(r"fake: script asked", text)) != 1:
        missing.append("one script only (one 0xFACE reaching the controller)")
    back = find(came_pat, went)
    if back is None:
        missing.append("the controller back")
        back = went
    if find(r"lovepads: pad \d+: vibration 0x6000 asked \(true\)", back) is None:
        missing.append("the second setVibration taken")
    rum = find(r"fake: rumble low=24576 high=24576 ", back)
    if rum is None:
        missing.append("a vibration through LÖVE reaching the controller (0x6000 on both motors)")
    elif find(r"fake: rumble low=0 high=0 lt=0 rt=0 ms=0", rum) is None:
        missing.append("the vibration stopped")
    if find(r"lovepads: pad \d+ at the end: a no, b no, leftx 0\.000, triggerleft 0\.000", back) is None:
        missing.append("the controller at rest at the end")
    if find(r"lovepads: quit", back) is None:
        missing.append("the game quit by itself")
    if missing:
        for m in missing:
            print(f"test-love-pad: FAIL: {m}")
        return 1
    print("test-love-pad: PASS (love.joystick: the controller, its script and setVibration)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
