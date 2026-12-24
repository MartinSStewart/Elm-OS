//! Threads that go before the rest.

/// Runs this thread before the programs that need the processor for long, so that the mouse
/// stays smooth while they keep it busy: only for threads that mostly wait. The programs and
/// threads it starts have the usual priority.
pub fn before_others() {
    // The kernel's own number for it (sched.h).
    const SCHED_RESET_ON_FORK: libc::c_int = 0x4000_0000;
    // SAFETY: plain system calls on this thread. musl's sched_setscheduler does nothing, so it's
    // the system call itself.
    unsafe {
        // Priority 0, the only one SCHED_OTHER has.
        let param: libc::sched_param = std::mem::zeroed();
        let policy = libc::SCHED_OTHER | SCHED_RESET_ON_FORK;
        if libc::syscall(libc::SYS_sched_setscheduler, 0, policy, &param) != 0
            || libc::setpriority(libc::PRIO_PROCESS, libc::syscall(libc::SYS_gettid) as libc::id_t, -15) != 0
        {
            eprintln!("[host] couldn't run a thread before the others: {}", std::io::Error::last_os_error());
        }
    }
}

#[cfg(test)]
mod tests {
    fn niceness() -> i32 {
        // SAFETY: a system call on this thread.
        unsafe { libc::getpriority(libc::PRIO_PROCESS, 0) }
    }

    /// Only root may raise it.
    #[test]
    fn not_for_the_threads_it_starts() {
        std::thread::spawn(|| {
            super::before_others();
            // SAFETY: asks who we are.
            if unsafe { libc::geteuid() } == 0 {
                assert_eq!(niceness(), -15);
            }
            assert_eq!(std::thread::spawn(niceness).join().unwrap(), 0);
        })
        .join()
        .unwrap();
    }
}
