//! The big conversation of a chapter. Every answer comes from the learner; cards only add to a
//! right moment and are never needed to win.

use std::collections::BTreeSet;

use content::Moment;

use crate::{Attempt, Step};

/// Cards that can be taken into one duel.
pub const HAND: usize = 4;
/// HYPOTHESIS: help halves the gain, so asking stays worthwhile.
const ALONE: u32 = 2;
const HELPED: u32 = 1;
const CARD: u32 = 1;

#[derive(Debug, Clone)]
pub struct Duel {
    source: content::Duel,
    hand: Vec<(String, Moment)>,
    played: BTreeSet<String>,
    card_this_turn: bool,
    at: usize,
    heart: u32,
    attempt: Attempt,
    answered: bool,
    helped: bool,
    seed: usize,
}

impl Duel {
    pub fn new(source: content::Duel, hand: Vec<(String, Moment)>, seed: usize) -> Self {
        Self {
            source,
            hand: hand.into_iter().take(HAND).collect(),
            played: BTreeSet::new(),
            card_this_turn: false,
            at: 0,
            heart: 0,
            attempt: Attempt::default(),
            answered: false,
            helped: false,
            seed,
        }
    }

    pub fn turn(&self) -> Option<&content::DuelTurn> {
        self.source.turns.get(self.at)
    }

    /// Turns done and in all.
    pub fn position(&self) -> (usize, usize) {
        (self.at, self.source.turns.len())
    }

    /// Open part of the heart and how much is needed.
    pub fn heart(&self) -> (u32, u32) {
        (self.heart, self.source.heart)
    }

    /// Cards in the hand and whether they were played.
    pub fn hand(&self) -> Vec<(String, bool)> {
        self.hand
            .iter()
            .map(|(id, _)| (id.clone(), self.played.contains(id)))
            .collect()
    }

    /// Positions of the replies in the order in which they are shown.
    pub fn order(&self) -> Vec<usize> {
        let count = self.turn().map_or(0, |t| t.replies.len());
        (0..count)
            .map(|n| (n + self.seed + self.at * 2) % count)
            .collect()
    }

    /// One card a turn, before answering. Returns whether it fits, or `None` when it cannot be
    /// played now.
    pub fn play(&mut self, card: &str) -> Option<bool> {
        let moment = self.hand.iter().find(|(id, _)| id == card)?.1;
        let turn = self.turn()?.moment;
        if self.card_this_turn || self.answered || self.played.contains(card) {
            return None;
        }
        self.card_this_turn = true;
        self.played.insert(card.into());
        let fits = turn == Some(moment);
        if fits {
            self.heart += CARD;
        }
        Some(fits)
    }

    /// `reply` is its position in the lesson.
    pub fn reply(&mut self, reply: usize) -> Step {
        let fits = self
            .turn()
            .and_then(|t| t.replies.get(reply))
            .is_some_and(|r| r.slip.is_none());
        let step = self.attempt.answer(fits);
        self.settle(step)
    }

    pub fn help(&mut self) -> Step {
        let step = self.attempt.help();
        self.settle(step)
    }

    fn settle(&mut self, step: Step) -> Step {
        self.answered = step != Step::Hint;
        self.helped |= self.attempt.helped();
        if step == Step::Solved {
            self.heart += if self.attempt.helped() { HELPED } else { ALONE };
        }
        step
    }

    /// Goes on after an answer. Returns whether it was right and whether it needed help.
    pub fn go_on(&mut self) -> Option<(bool, bool)> {
        if !self.answered {
            return None;
        }
        let result = (self.attempt.correct(), self.attempt.helped());
        self.at += 1;
        self.attempt = Attempt::default();
        self.answered = false;
        self.card_this_turn = false;
        Some(result)
    }

    pub fn over(&self) -> bool {
        self.turn().is_none()
    }

    pub fn won(&self) -> bool {
        self.over() && self.heart >= self.source.heart
    }

    pub fn helped(&self) -> bool {
        self.helped
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use content::Unit;

    fn duel(hand: &[(&str, Moment)]) -> Duel {
        let source = include_str!("../../../content/a1-01/french.toml");
        let unit = Unit::parse(source).expect("valid unit");
        let hand = hand.iter().map(|(id, m)| ((*id).into(), *m)).collect();
        Duel::new(unit.duel.expect("a duel"), hand, 1)
    }

    fn right(d: &Duel) -> usize {
        let replies = &d.turn().unwrap().replies;
        replies.iter().position(|r| r.slip.is_none()).unwrap()
    }

    #[test]
    fn good_answers_win_without_any_card() {
        let mut d = duel(&[]);
        while !d.over() {
            assert_eq!(d.reply(right(&d)), Step::Solved);
            assert_eq!(d.go_on(), Some((true, false)));
        }
        assert!(d.won() && !d.helped());
        assert_eq!(d.heart().0, 16);
    }

    #[test]
    fn cards_alone_never_win() {
        use Moment::{Greet, Leave, Name, Thank};
        let hand = [("a", Greet), ("b", Name), ("c", Thank), ("d", Leave)];
        let mut d = duel(&hand);
        while !d.over() {
            for (card, _) in d.hand() {
                let fits = hand.iter().find(|h| h.0 == card).map(|h| h.1);
                if fits == d.turn().unwrap().moment {
                    assert_eq!(d.play(&card), Some(true));
                }
            }
            assert_eq!(d.help(), Step::Hint);
            assert_eq!(d.help(), Step::Reveal);
            assert_eq!(d.go_on(), Some((false, true)));
        }
        assert_eq!(d.heart().0, 4);
        assert!(!d.won());
    }

    #[test]
    fn a_card_is_played_once_and_only_one_a_turn() {
        let mut d = duel(&[("a", Moment::Greet), ("b", Moment::Name)]);
        assert_eq!(d.play("unknown"), None);
        assert_eq!(d.play("b"), Some(false));
        assert_eq!(d.play("a"), None);
        assert_eq!(d.go_on(), None, "the answer comes first");
        d.reply(right(&d));
        d.go_on();
        assert_eq!(d.play("b"), None);
        assert_eq!(d.play("a"), Some(false));
        assert_eq!(d.heart().0, 2);
    }

    #[test]
    fn a_wrong_answer_brings_a_hint_and_half_the_gain() {
        let mut d = duel(&[]);
        let wrong = (right(&d) + 1) % 3;
        assert_eq!(d.reply(wrong), Step::Hint);
        assert_eq!(d.reply(right(&d)), Step::Solved);
        assert_eq!((d.heart().0, d.go_on()), (1, Some((true, true))));
    }

    #[test]
    fn the_right_reply_moves() {
        let mut d = duel(&[]);
        let mut places = BTreeSet::new();
        while !d.over() {
            let right = right(&d);
            places.insert(d.order().iter().position(|n| *n == right));
            d.reply(right);
            d.go_on();
        }
        assert_eq!(places.len(), 3);
    }
}
