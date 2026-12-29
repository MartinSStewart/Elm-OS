//! Threads whose stacks an unwinder can see the end of.
//!
//! At every garbage collection eco walks the Elm thread's stack with libunwind, out to
//! the function the thread started in. That is musl's `start`, which has no unwind
//! information, so libunwind looked for it through all that the program has (21 MB),
//! entry by entry. That took 13 ms and more, whatever there was to collect, at every
//! eighth frame (elm/src/Persist.elm).
//!
//! The linker's --wrap=pthread_create (ELM_LINK_ARGS in the Makefile) has every thread
//! start here instead, in a function whose unwind information says that nothing called it.

use std::ffi::{c_int, c_void};

type Start = extern "C" fn(*mut c_void) -> *mut c_void;

struct Thread {
    start: Start,
    arg: *mut c_void,
}

extern "C" {
    fn __real_pthread_create(
        thread: *mut libc::pthread_t,
        attributes: *const libc::pthread_attr_t,
        start: Start,
        arg: *mut c_void,
    ) -> c_int;

    fn elmos_thread_start(arg: *mut c_void) -> *mut c_void;
}

// An undefined return address is how unwind information marks the outermost frame.
std::arch::global_asm!(
    ".pushsection .text.elmos_thread_start,\"ax\",@progbits",
    ".globl elmos_thread_start",
    ".type elmos_thread_start,@function",
    "elmos_thread_start:",
    ".cfi_startproc",
    ".cfi_undefined rip",
    "sub rsp, 8",
    ".cfi_adjust_cfa_offset 8",
    "call {run}",
    "add rsp, 8",
    ".cfi_adjust_cfa_offset -8",
    "ret",
    ".cfi_endproc",
    ".size elmos_thread_start, .-elmos_thread_start",
    ".popsection",
    run = sym run,
);

extern "C" fn run(thread: *mut c_void) -> *mut c_void {
    // SAFETY: the Box that __wrap_pthread_create gave this thread, and nothing else has.
    let Thread { start, arg } = *unsafe { Box::from_raw(thread as *mut Thread) };
    start(arg)
}

/// What every call of pthread_create in the Elm program is linked to.
///
/// # Safety
/// As pthread_create.
#[no_mangle]
pub unsafe extern "C" fn __wrap_pthread_create(
    thread: *mut libc::pthread_t,
    attributes: *const libc::pthread_attr_t,
    start: Start,
    arg: *mut c_void,
) -> c_int {
    let ours = Box::into_raw(Box::new(Thread { start, arg })) as *mut c_void;
    let start: Start = std::mem::transmute(elmos_thread_start as unsafe extern "C" fn(*mut c_void) -> *mut c_void);
    let error = __real_pthread_create(thread, attributes, start, ours);
    if error != 0 {
        drop(Box::from_raw(ours as *mut Thread));
    }
    error
}
