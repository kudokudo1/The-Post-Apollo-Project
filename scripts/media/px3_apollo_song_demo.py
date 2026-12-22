"""Apollo Song: optional silent synthetic desktop demo, outside the PX-3 UI."""
import math
import time

from px3_rhythm import Game, chart

TITLE = "Apollo Song"
KEYS = ("a", "s", "d")
DURATION = 8000
RECEIPT = ("synthetic", "apollo-song-demo")


def demo_chart():
    rate = 8000
    samples = [0] * (rate * DURATION // 1000)
    for ms, hz in ((1500, 85), (1990, 300), (2400, 1000), (2860, 300),
                   (3330, 85), (3990, 1000), (4430, 85), (4730, 300),
                   (5270, 1000), (5690, 85), (6250, 300), (6920, 1000)):
        for i in range(400):
            samples[ms * 8 + i] = round(11000 * math.sin(i * 2 * math.pi * hz / rate))
    return chart(samples, rate)


def main():
    import tkinter as tk

    window = tk.Tk()
    window.title(TITLE)
    canvas = tk.Canvas(window, width=420, height=456, bg="#10152c", highlightthickness=0)
    canvas.pack()
    game = Game(demo_chart(), RECEIPT)
    started = impact = 0.0
    impact_lane = 0
    held = set()

    def position():
        return min(DURATION, (time.monotonic() - started) * 1000)

    def press(event):
        nonlocal started, impact, impact_lane
        key = event.keysym.lower()
        if key in held:
            return
        held.add(key)
        if key == "space":
            started = time.monotonic()
            impact = 0.0
            game.start(RECEIPT, 0)
        elif key == "escape":
            game.stop()
        elif key in KEYS and game.playing:
            lane = KEYS.index(key)
            if game.hit(lane, RECEIPT, position()):
                impact, impact_lane = time.monotonic(), lane

    def release(event):
        held.discard(event.keysym.lower())

    def paint():
        if game.playing:
            game.tick(RECEIPT, position())
            if game.position >= DURATION:
                game.stop()
        canvas.delete("all")
        canvas.create_text(210, 24, text=TITLE, fill="#f0e7ff", font=("TkDefaultFont", 18))
        canvas.create_text(210, 52, text="SPACE: begin  ·  ESC: stop  ·  Silent practice",
                           fill="#baacf0")
        for lane, key in enumerate(KEYS):
            x = 90 + lane * 120
            colour = ("#7eead3", "#e792db", "#ffd98c")[lane]
            canvas.create_line(x, 74, x, 356, fill="#424a6b", dash=(3, 6))
            canvas.create_line(x-45, 356, x+45, 356, fill=colour, width=2)
            canvas.create_text(x, 381, text=key.upper(), fill=colour)
            if lane == impact_lane and time.monotonic() - impact < .16:
                canvas.create_oval(x-19, 337, x+19, 375, outline=colour, width=3)
        if game.playing:
            for i, note in enumerate(game.notes):
                lead = note.ms - game.position
                if i in game.consumed or not -game.window <= lead <= 1250:
                    continue
                x, y = 90 + note.lane * 120, 356 - lead * .20
                canvas.create_polygon(x-11, y-2, x-7, y-11, x+7, y-9,
                                      x+12, y+2, x+5, y+10, x-8, y+7,
                                      fill="#a7acdb", outline="#ded8f5", width=2)
        canvas.create_text(210, 416, fill="#f0e7ff",
                           text=f"Cleared {game.hits}  ·  Missed {game.misses}  ·  Streak {game.combo}")
        window.after(16, paint)

    window.bind("<KeyPress>", press)
    window.bind("<KeyRelease>", release)
    window.bind("<FocusOut>", lambda _: held.clear())
    paint()
    window.mainloop()


if __name__ == "__main__":
    main()
