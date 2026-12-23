"""Run with: python3 -m unittest discover evals"""

import unittest

import numpy as np

from voice_lab import background, error, join, levels, pitch, semitones, sentences

RATE = 24_000


def tone(seconds, hertz=200):
    """A buzzing voice-like sound with silence around it."""
    t = np.arange(int(seconds * RATE)) / RATE
    voice = sum(np.sin(2 * np.pi * hertz * k * t) / k for k in range(1, 12))
    return np.concatenate([np.zeros(RATE // 5), voice * 0.2, np.zeros(RATE // 5)])


class VoiceLab(unittest.TestCase):
    def test_lines_split_only_at_sentence_ends(self):
        for text, parts in {
            "Hello! I'm Maya. What's your name?": 3,
            "I'd like a coffee, please.": 1,
            "Ah, super\u00a0! Mon cours va commencer. À plus tard\u00a0!": 3,
            "真好！我要上课了。再见！": 3,
            "أَهْلًا وَسَهْلًا! بَدَأَ دَرْسِي. إِلَى اللِّقَاءِ!": 3,
            "كيفك؟ شو أخبارك؟": 2,
        }.items():
            found = sentences(text)
            self.assertEqual(len(found), parts, found)
            self.assertEqual("".join("".join(found).split()), "".join(text.split()))

    def test_pause_and_speed_follow_the_level_and_pitch_stays(self):
        natural = join([tone(1), tone(1)], RATE, 1.0, 200)
        slow = join([tone(1), tone(1)], RATE, 1.2, 500)
        self.assertAlmostEqual(len(natural) / RATE, 2.2 + 0.12, delta=0.05)
        self.assertAlmostEqual(len(slow) / RATE, 2.9 + 0.14, delta=0.08)
        quiet = np.sum(levels(slow, RATE)[20:-20] < -40) / 100
        self.assertAlmostEqual(quiet, 0.5 + 0.07, delta=0.05)
        self.assertLess(semitones(pitch(natural, RATE), pitch(slow, RATE)), 0.3)

    def test_hum_is_noticed(self):
        line = join([tone(1), tone(1)], RATE, 1.0, 500)
        hum = 0.1 * np.sin(2 * np.pi * 100 * np.arange(len(line)) / RATE)
        self.assertLess(background(line, RATE), -40)
        self.assertGreater(background(line + hum, RATE), -20)

    def test_spelling_that_cannot_be_heard_is_ignored(self):
        self.assertEqual(error("ما اسمك", "مَا اسْمُكَ؟"), 0)
        self.assertEqual(error("你是哪國人", "你是哪国人？"), 0)
        self.assertGreater(error("Wo ist der Hof", "Wo ist der Bahnhof?"), 0.2)


if __name__ == "__main__":
    unittest.main()
