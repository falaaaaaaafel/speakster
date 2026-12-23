"""Estimates what one tutor subscriber costs per month, from the real prompt file.

No API is called: tokens are estimated from characters, so treat the result as +/-30%.
Prices per million tokens as listed on 2026-12-10.
"""
import pathlib

PRICES = {  # input, cache write (1.25x), cache read, output
    "Sonnet 5.6": (2.00, 2.50, 0.10, 10.00),
    "Haiku 5.5": (0.10, 0.125, 0.01, 0.50),
}
RATE, PRO, DAYS = 18_393, 149_000, 30
CHARS_PER_TOKEN = 3.0  # Indonesian prose; not measured
prompt = pathlib.Path(__file__).parents[1].joinpath("prompts/tutor.md").read_text(encoding="utf-8")
SYSTEM = len(prompt) / CHARS_PER_TOKEN + 700  # filled placeholders, persona card and output schema
USER, REPLY = 40, 220  # learner turn; JSON reply with corrections

def month(price, minutes, thinking, turns_per_minute=2):
    fresh, write, read, out = price
    turns, dollars, cached = int(minutes * turns_per_minute), 0.0, 0.0
    for turn in range(turns):
        new = USER + (SYSTEM if turn == 0 else REPLY + thinking)  # last answer enters the cache now
        dollars += (cached * read + new * write + (REPLY + thinking) * out) / 1e6
        cached += new
    return dollars * DAYS * RATE

print(f"system prompt about {SYSTEM:.0f} tokens")
for name, price in PRICES.items():
    for thinking in (0, 200, 500):
        row = [month(price, m, thinking) for m in (5, 15, 30)]
        print(f"{name:10} thinking {thinking:3}/turn: " + "  ".join(f"{m} min Rp{c:,.0f} (left {1 - c / PRO:.0%})" for m, c in zip((5, 15, 30), row)))

print("\nLongest daily use that still leaves 40% of the price, before fees and tax:")
for name, price in PRICES.items():
    for thinking in (0, 200, 500):
        best = max((m for m in range(1, 121) if month(price, m, thinking) <= 0.6 * PRO), default=0)
        print(f"{name:10} thinking {thinking:3}/turn: {best} min")
