//! UDP packets for Elm (`Effect::UdpListen`), such as the ones Syncthing's devices
//! broadcast to be found: each port on a thread of its own, until the computer restarts.
//! What is in them is Elm's to read, and not to trust: anyone on the network can send one.

use std::collections::HashSet;
use std::net::{Ipv4Addr, UdpSocket};
use std::sync::{Mutex, OnceLock};
use std::time::Duration;

use protocol::ToElm;

use crate::elm;

/// At least this long from one packet to the next: every one is written to the message
/// log, so a flood of them mustn't fill the disk.
const PAUSE: Duration = Duration::from_millis(20);
/// Longer packets are cut off.
const MAX_PACKET: usize = 4096;

fn ports() -> std::sync::MutexGuard<'static, HashSet<u16>> {
    static PORTS: OnceLock<Mutex<HashSet<u16>>> = OnceLock::new();
    PORTS.get_or_init(|| Mutex::new(HashSet::new())).lock().unwrap_or_else(|e| e.into_inner())
}

pub fn listen(port: u16) {
    if !ports().insert(port) {
        return;
    }
    let socket = match UdpSocket::bind((Ipv4Addr::UNSPECIFIED, port)) {
        Ok(socket) => socket,
        Err(e) => {
            log!("udp", "can't listen to port {port}: {e}");
            ports().remove(&port);
            return;
        }
    };
    log!("udp", "listening to port {port}");
    let spawned = std::thread::Builder::new().name("udp".into()).spawn(move || {
        let mut buffer = [0u8; MAX_PACKET];
        loop {
            match socket.recv_from(&mut buffer) {
                Ok((n, from)) => {
                    elm::send(&ToElm::UdpPacket { port, from: from.ip().to_string(), data: buffer[..n].to_vec() })
                }
                Err(e) => log!("udp", "port {port}: {e}"),
            }
            std::thread::sleep(PAUSE);
        }
    });
    if spawned.is_err() {
        ports().remove(&port);
    }
}
