//! C wrapper for the Automatic bitrate [`Driver`] over a transport this crate does not own: a
//! GameStream session whose host takes a rate over HTTP. No capacity probe runs, so the stream's
//! shape and the caller's cap bound the climb. One thread at a time per handle.

use crate::*;
use punktfunk_core::abr::{stream_ceiling_kbps, Action, Driver, DriverConfig};
use punktfunk_core::quic::{Codec, CHROMA_IDC_420};
use std::time::Instant;

/// A delay this far from the first one is a wrapped or restarted host clock, not a queue.
const CLOCK_JUMP_NS: i64 = 10_000_000_000;

/// The driver, with the delay every reading is taken against.
pub struct RateDriver {
    driver: Driver,
    base_ns: Option<i64>,
}

/// Running totals since the stream opened. None of them ever falls.
#[repr(C)]
#[derive(Clone, Copy, Debug, Default)]
pub struct PunktfunkRateTotals {
    pub packets_received: u64,
    pub bytes_received: u64,
    /// Lost packets that parity rebuilt.
    pub packets_recovered: u64,
    /// Lost packets that nothing rebuilt.
    pub packets_lost: u64,
    pub frames_dropped: u64,
}

impl RateDriver {
    fn new(start: u32, cap: u32, (w, h, hz): (u32, u32, u32), hevc: bool, now: Instant) -> Self {
        let codec = if hevc { Codec::H265 } else { Codec::H264 };
        let driver = Driver::new(
            DriverConfig {
                start_kbps: start,
                ceiling_cap_kbps: Some(cap.max(start)),
                stream_cap_kbps: stream_ceiling_kbps(w, h, hz, codec, 8, CHROMA_IDC_420),
                refresh_hz: hz,
                codec,
                bit_depth: 8,
                chroma_format: CHROMA_IDC_420,
                audio_reserved_kbps: 0,
                marks_repeats: false,
                probe: false,
                probe_target_kbps: None,
                ramp: false,
                probe_only: false,
                pin_kbps: None,
                fixed_kbps: None,
                floor_kbps: None,
            },
            now,
        );
        RateDriver {
            driver,
            base_ns: None,
        }
    }

    fn frame(&mut self, pts_ns: u64, first_ns: i64, whole_ns: i64) {
        let base = match self.base_ns {
            Some(b) if first_ns.saturating_sub(b).saturating_abs() < CLOCK_JUMP_NS => b,
            _ => *self.base_ns.insert(first_ns),
        };
        self.driver
            .on_shard_owd(pts_ns, i128::from(first_ns) - i128::from(base));
        self.driver
            .on_owd(pts_ns, i128::from(whole_ns) - i128::from(base));
        self.driver.on_au(false);
    }

    fn tick(&mut self, t: &PunktfunkRateTotals, now: Instant) -> Option<u32> {
        self.driver.on_stats(&punktfunk_core::stats::Stats {
            packets_received: t.packets_received,
            bytes_received: t.bytes_received,
            fec_recovered_shards: t.packets_recovered,
            partial_shards_lost: t.packets_lost,
            frames_dropped: t.frames_dropped,
            ..Default::default()
        });
        self.driver
            .tick(now)
            .actions
            .into_iter()
            .rev()
            .find_map(|a| match a {
                Action::SetBitrate(kbps) => Some(kbps),
                _ => None,
            })
    }
}

/// Create a driver running at `start_kbps` that never asks for more than `cap_kbps`. Free with
/// [`punktfunk_rate_free`]. Never returns NULL.
#[unsafe(no_mangle)]
pub extern "C" fn punktfunk_rate_new(
    start_kbps: u32,
    cap_kbps: u32,
    width: u32,
    height: u32,
    refresh_hz: u32,
    hevc: bool,
) -> *mut RateDriver {
    let mode = (width, height, refresh_hz);
    Box::into_raw(Box::new(RateDriver::new(
        start_kbps,
        cap_kbps,
        mode,
        hevc,
        Instant::now(),
    )))
}

/// Free a driver created by [`punktfunk_rate_new`]. NULL is a no-op.
///
/// # Safety
/// `r` was returned by [`punktfunk_rate_new`] and is not used after this call.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn punktfunk_rate_free(r: *mut RateDriver) {
    guard_void(|| {
        if !r.is_null() {
            // SAFETY: caller handle from `punktfunk_rate_new`, null-checked above.
            drop(unsafe { Box::from_raw(r) });
        }
    });
}

/// One received frame: the host's stamp, and how long after it the first packet and the whole
/// frame arrived, ns. The two clocks need not agree: only changes in the delay are read.
///
/// # Safety
/// `r` is a valid handle or NULL.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn punktfunk_rate_frame(
    r: *mut RateDriver,
    pts_ns: u64,
    first_packet_ns: i64,
    whole_frame_ns: i64,
) {
    guard_void(|| {
        // SAFETY: caller handle or null; `as_mut` never dereferences null.
        if let Some(r) = unsafe { r.as_mut() } {
            r.frame(pts_ns, first_packet_ns, whole_frame_ns);
        }
    });
}

/// Decode time since the last call: the sum in µs over `count` frames.
///
/// # Safety
/// `r` is a valid handle or NULL.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn punktfunk_rate_decode(r: *mut RateDriver, sum_us: u64, count: u32) {
    guard_void(|| {
        // SAFETY: caller handle or null; `as_mut` never dereferences null.
        if let Some(r) = unsafe { r.as_mut() } {
            r.driver.on_decode_latency(sum_us, count);
        }
    });
}

/// The decoder fell behind and the client threw its queue away.
///
/// # Safety
/// `r` is a valid handle or NULL.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn punktfunk_rate_backlog(r: *mut RateDriver) {
    guard_void(|| {
        // SAFETY: caller handle or null; `as_mut` never dereferences null.
        if let Some(r) = unsafe { r.as_mut() } {
            r.driver.on_decoder_backlog();
        }
    });
}

/// No climb for the next two seconds.
///
/// # Safety
/// `r` is a valid handle or NULL.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn punktfunk_rate_hold(r: *mut RateDriver) {
    guard_void(|| {
        // SAFETY: caller handle or null; `as_mut` never dereferences null.
        if let Some(r) = unsafe { r.as_mut() } {
            r.driver.hold_bitrate_growth(Instant::now());
        }
    });
}

/// The host's answer to an ask: the rate it now runs at, or 0 when the ask never landed.
///
/// # Safety
/// `r` is a valid handle or NULL.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn punktfunk_rate_answer(r: *mut RateDriver, asked_kbps: u32, kbps: u32) {
    guard_void(|| {
        // SAFETY: caller handle or null; `as_mut` never dereferences null.
        if let Some(r) = unsafe { r.as_mut() } {
            if kbps > 0 {
                r.driver.on_ack(kbps, None);
            } else {
                r.driver.on_request_dropped(asked_kbps);
            }
        }
    });
}

/// Judge what arrived since the last call. Returns the rate to ask the host for, kbps, or 0 to
/// leave it. Call it several times a second.
///
/// # Safety
/// `r` is a valid handle or NULL; `totals` is readable or NULL.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn punktfunk_rate_tick(
    r: *mut RateDriver,
    totals: *const PunktfunkRateTotals,
) -> u32 {
    std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| {
        // SAFETY: caller pointers or null; neither `as_mut` nor `as_ref` dereferences null.
        match unsafe { (r.as_mut(), totals.as_ref()) } {
            (Some(r), Some(t)) => r.tick(t, Instant::now()).unwrap_or(0),
            _ => 0,
        }
    }))
    .unwrap_or(0)
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::time::Duration;

    /// `secs` of 1440p120 over a link of `link_kbps` that queues, then drops, what it cannot
    /// carry, on a host whose clock is hours away and that grants every ask. The rate at the end
    /// of each second.
    fn run(start: u32, cap: u32, link_kbps: impl Fn(u64) -> u32, secs: u64) -> Vec<u32> {
        let at = Instant::now();
        let mut r = RateDriver::new(start, cap, (2560, 1440, 120), true, at);
        let mut t = PunktfunkRateTotals::default();
        let (mut rate, mut queued_bits, mut out) = (start, 0u64, Vec::new());
        for ms in 1..=secs * 1_000 {
            let link = u64::from(link_kbps(ms / 1_000));
            queued_bits = queued_bits.saturating_sub(link);
            if ms % 8 == 0 {
                let bits = u64::from(rate) * 8;
                let packets = bits / 8 / 1_392 + 1;
                queued_bits += bits;
                if queued_bits > link * 60 {
                    queued_bits = link * 60;
                    t.packets_lost += packets / 4;
                    t.frames_dropped += 1;
                }
                t.packets_received += packets;
                t.bytes_received += bits / 8;
                let delay = -30_000_000_000_000 + (queued_bits * 1_000_000 / link) as i64;
                r.frame(ms * 1_000_000, delay, delay + 1_000_000);
                r.driver.on_decode_latency(2_000, 1);
            }
            if let Some(kbps) = r.tick(&t, at + Duration::from_millis(ms)) {
                rate = kbps;
                r.driver.on_ack(kbps, None);
            }
            if ms % 1_000 == 0 {
                out.push(rate);
            }
        }
        out
    }

    #[test]
    fn a_clear_link_climbs_to_the_cap_and_no_further() {
        let rates = run(40_000, 90_000, |_| 900_000, 120);
        assert!(
            rates.iter().all(|&k| (40_000..=90_000).contains(&k)),
            "{rates:?}"
        );
        assert!(rates[119] >= 80_000, "{rates:?}");
    }

    #[test]
    fn a_link_that_shrinks_takes_the_rate_down_with_it() {
        let rates = run(
            80_000,
            200_000,
            |s| if s < 20 { 400_000 } else { 50_000 },
            60,
        );
        assert!(rates[19] >= 80_000, "{rates:?}");
        assert!(rates[40..].iter().all(|&k| k <= 60_000), "{rates:?}");
    }

    #[test]
    fn a_host_clock_that_wraps_costs_nothing() {
        let at = Instant::now();
        let mut r = RateDriver::new(50_000, 50_000, (1920, 1080, 60), true, at);
        let mut t = PunktfunkRateTotals::default();
        for ms in 1..20_000u64 {
            if ms % 16 == 0 {
                t.packets_received += 72;
                t.bytes_received += 100_000;
                let delay = if ms < 10_000 {
                    5_000_000
                } else {
                    47_721_000_000_000
                };
                r.frame(ms * 1_000_000, delay, delay + 1_000_000);
            }
            assert_eq!(r.tick(&t, at + Duration::from_millis(ms)), None, "{ms} ms");
        }
    }
}
