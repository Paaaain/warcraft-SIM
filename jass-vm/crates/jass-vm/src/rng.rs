//! Deterministic xorshift64* RNG shared by the VM host and the Lua bridge.
//!
//! This matches the SIM's `sim.util.U.rng` sequence exactly: seed transform,
//! `next_int` (high 53 bits modulo span) and `next_real` (53-bit fraction).

/// Per-runtime deterministic pseudo-random state.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Rng {
    state: u64,
}

impl Rng {
    /// Create an RNG from an optional seed. `None` uses the same default seed
    /// as the SIM's `U.rng(nil)`.
    pub fn new(seed: Option<i64>) -> Self {
        let mut rng = Self { state: 0 };
        rng.seed(seed);
        rng
    }

    /// Re-seed the RNG like `sim.util.U.rng(seed)`.
    pub fn seed(&mut self, seed: Option<i64>) {
        let base = seed.map_or(0x2545_F491_4F6C_DD1D, |value| value as u64);
        let mut state = base ^ 0x9E37_79B9_7F4A_7C15;
        if state == 0 {
            state = 0x2545_F491_4F6C_DD1D;
        }
        self.state = state;
    }

    /// Next raw xorshift64* output.
    pub fn next_u64(&mut self) -> u64 {
        let mut x = self.state;
        x ^= x >> 12;
        x ^= x << 25;
        x ^= x >> 27;
        self.state = x;
        x.wrapping_mul(0x2545_F491_4F6C_DD1D)
    }

    /// Integer in `[min, max]` (swaps bounds when reversed), matching
    /// `RNG:next_int` in `sim/util.lua`.
    pub fn next_int(&mut self, mut min: i64, mut max: i64) -> i64 {
        if min == max {
            return min;
        }
        if min > max {
            std::mem::swap(&mut min, &mut max);
        }
        let span = (max.wrapping_sub(min) as u64).wrapping_add(1);
        let value = self.next_u64() >> 11;
        min.wrapping_add((value % span) as i64)
    }

    /// Uniform real in `[0, 1)` with 53 significant bits.
    pub fn next_real(&mut self) -> f64 {
        (self.next_u64() >> 11) as f64 / 9_007_199_254_740_992.0
    }
}

#[cfg(test)]
mod tests {
    use super::Rng;

    #[test]
    fn matches_sim_rng_sequence() {
        let mut rng = Rng::new(Some(123));
        assert_eq!(rng.next_int(1, 10), 1);
        assert_eq!(rng.next_int(1, 10), 5);
        assert_eq!(rng.next_int(-5, 5), -4);

        let mut rng = Rng::new(Some(123));
        assert_eq!(rng.next_real(), 0.487_553_363_050_8);
        assert_eq!(rng.next_real(), 0.577_901_511_876_712_1);
        assert_eq!(rng.next_real(), 0.066_006_020_968_231_27);

        let mut rng = Rng::new(None);
        assert_eq!(rng.next_int(1, 100), 4);
        assert_eq!(rng.next_int(1, 100), 98);
    }
}
