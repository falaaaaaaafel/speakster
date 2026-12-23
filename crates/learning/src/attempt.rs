use serde::Serialize;

/// What the learner sees next. Help always grows in this order (E5, E9).
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize)]
#[serde(rename_all = "snake_case")]
pub enum Step {
    Solved,
    Hint,
    Reveal,
}

/// One exercise from first try to result.
#[derive(Debug, Clone, Copy, Default, PartialEq, Eq)]
pub struct Attempt {
    helped: bool,
    revealed: bool,
}

impl Attempt {
    pub fn answer(&mut self, correct: bool) -> Step {
        if correct && !self.revealed {
            Step::Solved
        } else {
            self.help()
        }
    }

    /// Called after a wrong answer and when the learner asks for help.
    pub fn help(&mut self) -> Step {
        self.revealed = self.helped;
        self.helped = true;
        if self.revealed {
            Step::Reveal
        } else {
            Step::Hint
        }
    }

    pub fn correct(self) -> bool {
        !self.revealed
    }

    pub fn helped(self) -> bool {
        self.helped
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::Rating;

    fn rating(a: Attempt) -> Rating {
        Rating::from_answer(a.correct(), a.helped())
    }

    #[test]
    fn help_comes_in_order_and_lowers_the_rating() {
        let mut a = Attempt::default();
        assert_eq!(a.answer(true), Step::Solved);
        assert_eq!(rating(a), Rating::Good);

        let mut a = Attempt::default();
        assert_eq!(a.answer(false), Step::Hint);
        assert_eq!(a.answer(true), Step::Solved);
        assert_eq!(rating(a), Rating::Hard);

        let mut a = Attempt::default();
        assert_eq!(a.help(), Step::Hint);
        assert_eq!(a.answer(false), Step::Reveal);
        assert_eq!(rating(a), Rating::Again);
    }
}
