"""Run with: python3 -m unittest discover evals"""

import unittest

import numpy as np

from voice_lab import background, error, even, gaps, loudness, pitch, said_once, semitones, sentences, speed, to_level

RATE = 24_000


def tone(seconds, hertz=200):
    """A buzzing voice-like sound with silence around it."""
    t = np.arange(int(seconds * RATE)) / RATE
    voice = sum(np.sin(2 * np.pi * hertz * k * t) / k for k in range(1, 12))
    return np.concatenate([np.zeros(RATE // 5), voice * 0.2, np.zeros(RATE // 5)])


class VoiceLab(unittest.TestCase):
    def test_a_word_said_twice_is_kept_once(self):
        word, wait = tone(0.7), np.zeros(RATE)
        twice = np.concatenate([word, wait, word])
        self.assertAlmostEqual(len(said_once(twice, RATE, "مَرْحَبًا")) / RATE, 1.0, delta=0.05)
        self.assertEqual(len(said_once(twice, RATE, "Hello! Hello!")), len(twice))
        self.assertEqual(len(said_once(word, RATE, "Hello")), len(word))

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
        line = np.concatenate([tone(1), tone(1)])  # one 0.4 s pause between two sentences
        natural = to_level(line, RATE, "One. Two.", 1.0, 0)
        slow = to_level(line, RATE, "One. Two.", 1.2, 700)
        self.assertAlmostEqual(len(natural) / RATE, 2.4 + 0.06, delta=0.05)
        self.assertAlmostEqual(len(slow) / RATE, 2.4 + 0.7 + 0.07, delta=0.08)
        self.assertEqual(len(gaps(slow, RATE)), 1)
        start, end = gaps(slow, RATE)[0]
        self.assertAlmostEqual((end - start) / RATE, 0.7, delta=0.05)
        self.assertLess(semitones(pitch(natural, RATE), pitch(slow, RATE)), 0.3)

    def test_a_pause_inside_one_sentence_is_left_alone(self):
        line = np.concatenate([tone(1), tone(1)])
        self.assertEqual(len(to_level(line, RATE, "Only one sentence.", 1.0, 700)), len(to_level(line, RATE, "Only one sentence.", 1.0, 0)))

    def test_speed_ignores_the_pauses(self):
        self.assertAlmostEqual(speed(np.concatenate([tone(1), tone(1)]), RATE, "Ten letters."), 5, delta=0.1)

    def test_quiet_lines_come_closer_but_stay_quieter(self):
        loud, quiet = tone(1), tone(1) * 0.1  # 20 dB apart
        self.assertAlmostEqual(loudness(even(loud)) - loudness(even(quiet)), 20 / 3, delta=0.1)
        self.assertLessEqual(np.abs(even(loud * 100)).max(), 0.98)

    def test_hum_is_noticed(self):
        line = np.concatenate([tone(1), tone(1)])
        hum = 0.1 * np.sin(2 * np.pi * 100 * np.arange(len(line)) / RATE)
        self.assertLess(background(line, RATE), -40)
        self.assertGreater(background(line + hum, RATE), -20)

    def test_spelling_that_cannot_be_heard_is_ignored(self):
        self.assertEqual(error("ما اسمك", "مَا اسْمُكَ؟"), 0)
        self.assertEqual(error("你是哪國人", "你是哪国人？"), 0)
        self.assertEqual(error("A plus tard !", "À plus tard !"), 0)
        self.assertGreater(error("Au revoir", "À plus tard !"), 0.5)
        self.assertGreater(error("Wo ist der Hof", "Wo ist der Bahnhof?"), 0.2)

    def test_our_names_are_free_but_other_words_are_not(self):
        self.assertEqual(error("Booty is here now.", "Budi is here now."), 0)
        self.assertEqual(error("不敌到了，课也开始了", "布迪到了，课也开始了。"), 0)
        self.assertGreater(error("Booty was there then.", "Budi is here now."), 0.3)


if __name__ == "__main__":
    unittest.main()
