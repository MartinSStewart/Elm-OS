//! The Elm program's end of its link to the host.
//!
//! The host (/init, host/init) runs the Elm program as a separate process,
//! /usr/lib/elmos/elm, so that the Elm program can be restarted, or replaced by a newer
//! build, while the host keeps the screen, the network, the data disk and the requests
//! it is working on. It gives the program one end of a Unix socket, as the file
//! descriptor in ELMOS_HOST_FD.
//!
//! This library is linked into the Elm program (with eco's runtime) and adds a
//! constructor that runs before eco's `main`. It carries Elm's ports over the socket
//! (protocol/src/link.rs has the format):
//!
//!   toHost   (bytes): Elm -> host, written as eco calls us
//!   fromHost (bytes): host -> Elm, read by a thread of ours and given to eco
//!
//! Both carry postcard-encoded messages (protocol/src/lib.rs); we pass them on as they
//! are, without reading them.
//!
//! When the host closes the socket, the program exits.

#[path = "../../protocol/src/link.rs"]
#[allow(dead_code)]
mod link;
mod no_curl;
mod threads;

use std::ffi::{c_char, c_int, c_void, CStr};
use std::io::Write;
use std::os::unix::io::FromRawFd;
use std::os::unix::net::UnixStream;
use std::sync::{Mutex, OnceLock};
use std::time::Duration;

/// One line on stderr in one write, so it can't be split by the host's lines.
macro_rules! log {
    ($($arg:tt)*) => {
        $crate::log_line(&format!("[elm] {}\n", format_args!($($arg)*)))
    };
}

pub(crate) fn log_line(line: &str) {
    // SAFETY: writes from a valid buffer; a short write only cuts the line.
    unsafe { libc::write(2, line.as_ptr() as *const c_void, line.len()) };
}
pub(crate) use log;

/// eco's `eco_port`: a port's handle, valid for the life of the process.
#[repr(C)]
struct EcoPort {
    _private: [u8; 0],
}

/// eco's `eco_value`: a cursor at an Elm value, 64 bytes, read only through eco's functions.
#[repr(C)]
struct EcoValue {
    _words: [u64; 8],
}

type ValueCallback = extern "C" fn(payload: *const EcoValue, user: *mut c_void);

// eco's port API (include/eco/eco_embed.h in eco's bundle).
extern "C" {
    fn eco_port_get(name: *const c_char) -> *mut EcoPort;
    fn eco_port_send_buffer(
        port: *mut EcoPort,
        data: *const u8,
        length: usize,
        release: Option<extern "C" fn(*mut c_void)>,
        ctx: *mut c_void,
    ) -> c_int;
    fn eco_port_subscribe_value(
        port: *mut EcoPort,
        cb: ValueCallback,
        user: *mut c_void,
        destroy: Option<extern "C" fn(*mut c_void)>,
    ) -> c_int;
    fn eco_value_bytes(value: *const EcoValue, data: *mut *const u8, length: *mut usize);
}

/// Our end of the socket, for writing; eco calls us on Elm's thread.
static TO_HOST: OnceLock<Mutex<UnixStream>> = OnceLock::new();

/// Runs before eco's `main`: the linker puts it in .init_array, and the Makefile keeps
/// this object in the link with `-u elmos_link_init`.
#[used]
#[link_section = ".init_array"]
static INIT: extern "C" fn() = elmos_link_init;

#[no_mangle]
pub extern "C" fn elmos_link_init() {
    let Some(fd) = std::env::var("ELMOS_HOST_FD").ok().and_then(|v| v.parse::<i32>().ok()) else {
        log!("ELMOS_HOST_FD isn't set: this program is started by Elm OS's /init");
        std::process::exit(1);
    };
    // The host going away must end us, not kill us with SIGPIPE mid-write.
    // SAFETY: ignoring a signal.
    unsafe { libc::signal(libc::SIGPIPE, libc::SIG_IGN) };
    // SAFETY: the host passed us this descriptor for our own use.
    let stream = unsafe { UnixStream::from_raw_fd(fd) };
    let reader = stream.try_clone().expect("clone the socket to the host");
    let _ = TO_HOST.set(Mutex::new(stream));

    subscribe_bytes(c"toHost", |message| write(link::TO_HOST, message));

    std::thread::Builder::new()
        .name("from host".into())
        .spawn(move || from_host(reader))
        .expect("start the thread that reads from the host");
}

fn write(kind: u8, payload: &[u8]) {
    let Some(stream) = TO_HOST.get() else { return };
    let mut stream = stream.lock().unwrap_or_else(|e| e.into_inner());
    if let Err(e) = link::write_message(&mut *stream, kind, payload).and_then(|_| stream.flush()) {
        log!("the host has gone ({e}); exiting");
        std::process::exit(0);
    }
}

/// Gives each message from the host to Elm, in order.
fn from_host(mut stream: UnixStream) {
    loop {
        match link::read_message(&mut stream) {
            Ok((link::FROM_HOST, message)) => send(&message),
            Ok((kind, _)) => log!("a message of kind {kind} from the host"),
            Err(e) => {
                log!("the host has gone ({e}); exiting");
                std::process::exit(0);
            }
        }
    }
}

/// Sends one message on `fromHost`. Until Elm has registered its ports, which it does
/// as it starts, eco refuses: wait for it (only this thread sends, so in order).
fn send(message: &[u8]) {
    for _ in 0..10_000 {
        // SAFETY: a static NUL-terminated name, whose handle eco keeps for the life of the
        // process, and bytes eco copies before returning (no release function).
        let sent = unsafe {
            let port = eco_port_get(c"fromHost".as_ptr());
            eco_port_send_buffer(port, message.as_ptr(), message.len(), None, std::ptr::null_mut())
        };
        if sent == 0 {
            return;
        }
        std::thread::sleep(Duration::from_millis(1));
    }
    log!("Elm didn't take a message of {} bytes", message.len());
}

/// Calls `f` with the bytes of each value Elm sends on the bytes port `port`, on Elm's
/// thread. eco lends `f` the Elm value's own bytes for as long as the call lasts.
fn subscribe_bytes(port: &'static CStr, f: fn(&[u8])) {
    extern "C" fn trampoline(payload: *const EcoValue, user: *mut c_void) {
        let mut data: *const u8 = std::ptr::null();
        let mut length: usize = 0;
        // SAFETY: `user` is the fn pointer we registered, and `payload` is eco's cursor at
        // the port's Bytes value, valid during the call; eco points `data` at its `length`
        // bytes, in place (data may be null when length is 0).
        let f: fn(&[u8]) = unsafe { std::mem::transmute(user) };
        unsafe { eco_value_bytes(payload, &mut data, &mut length) };
        let bytes = if length == 0 || data.is_null() { &[][..] } else { unsafe { std::slice::from_raw_parts(data, length) } };
        f(bytes);
    }
    // SAFETY: a static port name and a plain function pointer as user data, which needs no
    // destroy function.
    unsafe { eco_port_subscribe_value(eco_port_get(port.as_ptr()), trampoline, f as *mut c_void, None) };
}
