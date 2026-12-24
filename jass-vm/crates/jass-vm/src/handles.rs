//! Handle IDs and counters owned by the VM host.
//!
//! The Lua SIM keeps the mutable Lua state/leak metadata for each handle, but
//! IDs and the numeric counters (`created`, `destroyed`, `alive`, `max_id`,
//! and per-type counts) are allocated and maintained here. The DLL exposes
//! this allocator through `handle_alloc`, `handle_release`, `handle_stats`
//! and `handle_count`, so Lua no longer increments handle counters itself.

use std::collections::{BTreeMap, HashMap};

/// First game handle id, matching Warcraft III and the SIM's previous Lua
/// registry (`0x100000`).
pub const FIRST_HANDLE_ID: u32 = 0x10_0000;

/// Snapshot of the handle counters maintained by [`HandleAllocator`].
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct HandleStats {
    pub created: u64,
    pub destroyed: u64,
    pub alive: u64,
    pub next_id: u32,
    pub max_id: u32,
    /// Currently live handles by type. Types with zero live handles are omitted.
    pub counts: BTreeMap<String, u64>,
}

/// Allocates non-reused handle ids and owns the live-handle counters.
#[derive(Clone, Debug)]
pub struct HandleAllocator {
    next_id: u32,
    created: u64,
    destroyed: u64,
    live: HashMap<u32, String>,
    counts: BTreeMap<String, u64>,
}

impl Default for HandleAllocator {
    fn default() -> Self {
        Self::new()
    }
}

impl HandleAllocator {
    pub fn new() -> Self {
        Self {
            next_id: FIRST_HANDLE_ID,
            created: 0,
            destroyed: 0,
            live: HashMap::new(),
            counts: BTreeMap::new(),
        }
    }

    /// Allocate the next id and return `(id, creation_sequence)`.
    ///
    /// Ids are never reused, matching the SIM's documented behavior. The
    /// creation sequence is zero-based and equals the old Lua
    /// `created_total` value before increment.
    pub fn alloc(&mut self, kind: &str) -> (u32, u64) {
        let id = self.next_id;
        let sequence = self.created;
        self.next_id = self.next_id.wrapping_add(1).max(1);
        self.created += 1;
        self.live.insert(id, kind.to_owned());
        *self.counts.entry(kind.to_owned()).or_insert(0) += 1;
        (id, sequence)
    }

    /// Mark a live handle destroyed. Returns false for unknown or already
    /// destroyed ids (double releases do not change counters).
    pub fn release(&mut self, id: u32) -> bool {
        let Some(kind) = self.live.remove(&id) else {
            return false;
        };
        self.destroyed += 1;
        if let Some(count) = self.counts.get_mut(&kind) {
            if *count > 1 {
                *count -= 1;
            } else {
                self.counts.remove(&kind);
            }
        }
        true
    }

    pub fn stats(&self) -> HandleStats {
        HandleStats {
            created: self.created,
            destroyed: self.destroyed,
            alive: self.created - self.destroyed,
            next_id: self.next_id,
            max_id: self.next_id.wrapping_sub(1),
            counts: self.counts.clone(),
        }
    }

    pub fn count(&self, kind: &str) -> u64 {
        self.counts.get(kind).copied().unwrap_or(0)
    }

    pub fn alive_count(&self) -> u64 {
        self.created - self.destroyed
    }

    pub fn max_id(&self) -> u32 {
        self.next_id.wrapping_sub(1)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn alloc_release_stats_and_counts() {
        let mut handles = HandleAllocator::new();
        assert_eq!(handles.alive_count(), 0);
        assert_eq!(handles.max_id(), FIRST_HANDLE_ID - 1);

        let (first, first_seq) = handles.alloc("location");
        let (second, second_seq) = handles.alloc("timer");
        let (third, _) = handles.alloc("location");
        assert_eq!(first, 0x100000);
        assert_eq!(second, 0x100001);
        assert_eq!(third, 0x100002);
        assert_eq!((first_seq, second_seq), (0, 1));

        let stats = handles.stats();
        assert_eq!(stats.created, 3);
        assert_eq!(stats.destroyed, 0);
        assert_eq!(stats.alive, 3);
        assert_eq!(stats.max_id, 0x100002);
        assert_eq!(stats.counts["location"], 2);
        assert_eq!(stats.counts["timer"], 1);
        assert_eq!(handles.count("unit"), 0);

        assert!(handles.release(second));
        assert!(!handles.release(second), "double release must be ignored");
        assert!(!handles.release(0xDEAD_BEEF));
        let stats = handles.stats();
        assert_eq!(stats.destroyed, 1);
        assert_eq!(stats.alive, 2);
        assert_eq!(stats.max_id, 0x100002, "released ids are not reused");
        assert_eq!(handles.count("timer"), 0);
        assert!(!stats.counts.contains_key("timer"));
        assert_eq!(stats.counts["location"], 2);
    }
}
