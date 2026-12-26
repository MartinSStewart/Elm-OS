//! TLS connections for Elm, for protocols that aren't HTTP (IMAP, for the email app),
//! each on a thread of its own. The TLS is the same as websocket.rs's (rustls with ring,
//! Mozilla's CA list compiled in). This only moves bytes: what they mean is Elm's.
//!
//!   Effect::TlsOpen { id, host, port }
//!   -> ToElm::TlsOpened { id }          the handshake is done, the certificate checked
//!   -> ToElm::TlsData { id, data }      bytes from the server, as they come
//!   -> ToElm::TlsClosed { id, reason }  once, at the end, failed opens included
//!   Effect::TlsSend { id, data }
//!   Effect::TlsClose { id }
//!
//! `Effect::TlsOpenPeer` is the same for a peer that no CA vouches for (Syncthing's
//! devices), answered with `ToElm::TlsPeerOpened { id, certificate }`. Both sides show a
//! certificate they made themselves (ours is from `Effect::MakeCertificate`), and the
//! handshake proves they have its key: whose it is, Elm checks. What such a peer sends comes
//! split into messages (bep.rs), as `ToElm::PeerMessage`s, and only as fast as Elm deals with
//! them (`PEER_MESSAGES`).
//!
//! A connection belongs to the host, so it outlasts an Elm program that is replaced; the
//! email app gives each session a fresh id and closes the ones it gives up on.

use std::collections::HashMap;
use std::io::{ErrorKind, Read, Write};
use std::net::{TcpStream, ToSocketAddrs};
use std::sync::mpsc::{self, Receiver, RecvTimeoutError, Sender};
use std::sync::{Arc, Mutex, OnceLock};
use std::time::{Duration, Instant};

use protocol::{PeerMessage, ToElm};
use rustls::client::danger::{HandshakeSignatureValid, ServerCertVerified, ServerCertVerifier};
use rustls::crypto::{ring::default_provider, verify_tls12_signature, verify_tls13_signature, WebPkiSupportedAlgorithms};
use rustls::pki_types::{CertificateDer, PrivatePkcs8KeyDer, ServerName, UnixTime};

use crate::{bep, elm, parts};
use crate::websocket::{tls_config, Stream};

const CONNECT_TIMEOUT: Duration = Duration::from_secs(15);
/// How often a connection's thread looks for bytes from Elm to send, while waiting for
/// the server.
const POLL: Duration = Duration::from_millis(10);
/// The same for a moment (`BUSY`) after something came or went: thousands of small files are
/// each asked for once the one before came.
const POLL_BUSY: Duration = Duration::from_millis(1);
const BUSY: Duration = Duration::from_millis(100);
const CHUNK: usize = 64 * 1024;
/// While this many of a peer's messages haven't been dealt with (`Effect::PeerMessagesDone`),
/// no more is read from it. A Syncthing device sends a list of all its files as fast as it can,
/// which was more than the program could take: it was frozen for as long as that went on.
const PEER_MESSAGES: u64 = 32;

enum Command {
    Send(Vec<u8>),
    PeerMessagesDone(u64),
    Close,
}

fn connections() -> &'static Mutex<HashMap<String, Sender<Command>>> {
    static CONNECTIONS: OnceLock<Mutex<HashMap<String, Sender<Command>>>> = OnceLock::new();
    CONNECTIONS.get_or_init(|| Mutex::new(HashMap::new()))
}

fn lock() -> std::sync::MutexGuard<'static, HashMap<String, Sender<Command>>> {
    connections().lock().unwrap_or_else(|e| e.into_inner())
}

/// How a connection to a peer (`Effect::TlsOpenPeer`) differs from one to a server.
pub struct Peer {
    pub certificate: Vec<u8>,
    pub key: Vec<u8>,
    pub protocol: String,
}

pub fn open(id: String, host: String, port: u16) {
    start(id, host, port, None);
}

pub fn open_peer(id: String, host: String, port: u16, peer: Peer) {
    start(id, host, port, Some(peer));
}

/// A new key, and a certificate for it signed with itself. It lasts until 4096, rcgen's
/// default: only its key matters.
pub fn make_certificate(name: &str) {
    let made = rcgen::KeyPair::generate_for(&rcgen::PKCS_ED25519).and_then(|key| {
        let mut params = rcgen::CertificateParams::new(vec![name.to_owned()])?;
        params.distinguished_name = rcgen::DistinguishedName::new();
        params.distinguished_name.push(rcgen::DnType::CommonName, name);
        let certificate = params.self_signed(&key)?;
        Ok(ToElm::Certificate { certificate: certificate.der().to_vec(), key: key.serialize_der() })
    });
    match made {
        Ok(certificate) => elm::send(&certificate),
        Err(e) => log!("tls", "making a certificate: {e}"),
    }
}

fn start(id: String, host: String, port: u16, peer: Option<Peer>) {
    let (tx, rx) = mpsc::channel();
    {
        let mut c = lock();
        if c.contains_key(&id) {
            log!("tls", "{id} is open already");
            return;
        }
        c.insert(id.clone(), tx);
    }
    let spawned = std::thread::Builder::new().name("tls".into()).spawn({
        let id = id.clone();
        move || {
            let reason = match connect(&host, port, peer.as_ref()) {
                Ok(stream) => {
                    log!("tls", "{id}: connected to {host}:{port}");
                    elm::send(&match &peer {
                        None => ToElm::TlsOpened { id: id.clone() },
                        Some(_) => ToElm::TlsPeerOpened { id: id.clone(), certificate: peer_certificate(&stream) },
                    });
                    run(&id, stream, rx, peer.is_some())
                }
                Err(e) => e,
            };
            log!("tls", "{id}: closed ({reason})");
            lock().remove(&id);
            elm::send(&ToElm::TlsClosed { id, reason });
        }
    });
    if spawned.is_err() {
        lock().remove(&id);
        elm::send(&ToElm::TlsClosed { id, reason: "couldn't start a thread".into() });
    }
}

pub fn send(id: &str, data: Vec<u8>) {
    match lock().get(id) {
        Some(tx) => {
            let _ = tx.send(Command::Send(data));
        }
        None => not_open(id),
    }
}

/// Elm uses a connection from before the computer restarted, most likely: its Model came back
/// with it still open.
fn not_open(id: &str) {
    log!("tls", "{id} isn't open");
    elm::send(&ToElm::TlsClosed { id: id.to_owned(), reason: "it isn't open".into() });
}

/// Effect::PeerMessagesDone.
pub fn peer_messages_done(id: &str, count: u64) {
    match lock().get(id) {
        Some(tx) => {
            let _ = tx.send(Command::PeerMessagesDone(count));
        }
        None => not_open(id),
    }
}

pub fn close(id: &str) {
    if let Some(tx) = lock().get(id) {
        let _ = tx.send(Command::Close);
    }
}

/// The peer's certificate, DER.
fn peer_certificate(stream: &Stream) -> Vec<u8> {
    match stream {
        Stream::Tls(s) => s.conn.peer_certificates().and_then(|c| c.first()).map(|c| c.to_vec()).unwrap_or_default(),
        Stream::Plain(_) => Vec::new(),
    }
}

/// Takes any certificate, but only from a peer that has its key.
#[derive(Debug)]
struct AnyCertificate(WebPkiSupportedAlgorithms);

impl ServerCertVerifier for AnyCertificate {
    fn verify_server_cert(
        &self,
        _: &CertificateDer<'_>,
        _: &[CertificateDer<'_>],
        _: &ServerName<'_>,
        _: &[u8],
        _: UnixTime,
    ) -> Result<ServerCertVerified, rustls::Error> {
        Ok(ServerCertVerified::assertion())
    }
    fn verify_tls12_signature(
        &self,
        message: &[u8],
        cert: &CertificateDer<'_>,
        signed: &rustls::DigitallySignedStruct,
    ) -> Result<HandshakeSignatureValid, rustls::Error> {
        verify_tls12_signature(message, cert, signed, &self.0)
    }
    fn verify_tls13_signature(
        &self,
        message: &[u8],
        cert: &CertificateDer<'_>,
        signed: &rustls::DigitallySignedStruct,
    ) -> Result<HandshakeSignatureValid, rustls::Error> {
        verify_tls13_signature(message, cert, signed, &self.0)
    }
    fn supported_verify_schemes(&self) -> Vec<rustls::SignatureScheme> {
        self.0.supported_schemes()
    }
}

fn peer_config(peer: &Peer) -> Result<Arc<rustls::ClientConfig>, rustls::Error> {
    let provider = Arc::new(default_provider());
    let verifier = AnyCertificate(provider.signature_verification_algorithms);
    let mut config = rustls::ClientConfig::builder_with_provider(provider)
        .with_safe_default_protocol_versions()?
        .dangerous()
        .with_custom_certificate_verifier(Arc::new(verifier))
        .with_client_auth_cert(
            vec![CertificateDer::from(peer.certificate.clone())],
            PrivatePkcs8KeyDer::from(peer.key.clone()).into(),
        )?;
    config.alpn_protocols = vec![peer.protocol.clone().into_bytes()];
    Ok(Arc::new(config))
}

fn connect(host: &str, port: u16, peer: Option<&Peer>) -> Result<Stream, String> {
    let address = (host, port)
        .to_socket_addrs()
        .map_err(|e| format!("can't find {host}: {e}"))?
        .next()
        .ok_or_else(|| format!("can't find {host}"))?;
    let tcp = TcpStream::connect_timeout(&address, CONNECT_TIMEOUT).map_err(|e| format!("can't connect: {e}"))?;
    tcp.set_read_timeout(Some(CONNECT_TIMEOUT)).map_err(|e| e.to_string())?;
    tcp.set_write_timeout(Some(CONNECT_TIMEOUT)).map_err(|e| e.to_string())?;
    tcp.set_nodelay(true).ok();
    let config = match peer {
        None => tls_config(),
        Some(peer) => peer_config(peer).map_err(|e| format!("TLS: {e}"))?,
    };
    let name = ServerName::try_from(host.to_owned()).map_err(|e| format!("bad host: {e}"))?;
    let connection = rustls::ClientConnection::new(config, name).map_err(|e| format!("TLS: {e}"))?;
    let mut stream = Stream::Tls(Box::new(rustls::StreamOwned::new(connection, tcp)));
    // Finish the handshake now, so a bad certificate fails the open, not the first send.
    if let Stream::Tls(s) = &mut stream {
        while s.conn.is_handshaking() {
            s.conn.complete_io(&mut s.sock).map_err(|e| format!("TLS: {e}"))?;
        }
    }
    stream.tcp().set_read_timeout(Some(POLL)).map_err(|e| e.to_string())?;
    Ok(stream)
}

fn waiting(e: &std::io::Error) -> bool {
    matches!(e.kind(), ErrorKind::WouldBlock | ErrorKind::TimedOut)
}

/// What has come from a peer.
#[derive(Default)]
struct FromPeer {
    reader: bep::Reader,
    /// How many of its messages went to Elm, and how many Elm has dealt with.
    sent: u64,
    done: u64,
}

impl FromPeer {
    fn received(&mut self, id: &str, data: &[u8]) -> Result<(), String> {
        for frame in self.reader.feed(data)? {
            let message = match frame {
                bep::Frame::Hello(hello) => PeerMessage::Hello(hello),
                bep::Frame::Message { kind, body } => PeerMessage::Message { kind, body: crate::http::stored(body) },
                bep::Frame::Response { request, error, data } => {
                    let part = parts::keep(id, &data).map_err(|e| format!("writing to the disk: {e}"))?;
                    PeerMessage::Block { request, error, part, size: data.len() as u32 }
                }
            };
            self.sent += 1;
            elm::send(&ToElm::PeerMessage { id: id.to_owned(), message });
        }
        Ok(())
    }
}

/// Sends what Elm asks and reads what the server sends, until one side closes. Returns
/// why it closed.
fn run(id: &str, stream: Stream, commands: Receiver<Command>, is_peer: bool) -> String {
    let mut peer = is_peer.then(FromPeer::default);
    let reason = exchange(id, stream, commands, &mut peer);
    parts::connection_closed(id);
    reason
}

fn exchange(id: &str, mut stream: Stream, commands: Receiver<Command>, peer: &mut Option<FromPeer>) -> String {
    let mut buffer = vec![0u8; CHUNK];
    let mut last_active = Instant::now();
    let mut poll = POLL;
    loop {
        let wanted = if last_active.elapsed() < BUSY { POLL_BUSY } else { POLL };
        if wanted != poll && stream.tcp().set_read_timeout(Some(wanted)).is_ok() {
            poll = wanted;
        }
        // Elm has more than enough of the peer's messages: only what it sends goes on.
        let full = peer.as_ref().is_some_and(|p| p.sent - p.done >= PEER_MESSAGES);
        let mut wait = if full { POLL } else { Duration::ZERO };
        loop {
            match commands.recv_timeout(wait) {
                Ok(Command::Send(data)) => {
                    last_active = Instant::now();
                    if let Err(e) = stream.write_all(&data).and_then(|()| stream.flush()) {
                        if !waiting(&e) {
                            return format!("sending: {e}");
                        }
                    }
                }
                Ok(Command::PeerMessagesDone(count)) => {
                    if let Some(p) = peer {
                        p.done = count.clamp(p.done, p.sent);
                    }
                }
                Ok(Command::Close) | Err(RecvTimeoutError::Disconnected) => return "closed by Elm".into(),
                Err(RecvTimeoutError::Timeout) => break,
            }
            wait = Duration::ZERO;
        }
        if peer.as_ref().is_some_and(|p| p.sent - p.done >= PEER_MESSAGES) {
            continue;
        }
        match stream.read(&mut buffer) {
            Ok(0) => return "closed by the server".into(),
            Ok(n) => {
                last_active = Instant::now();
                match peer {
                    None => elm::send(&ToElm::TlsData { id: id.to_owned(), data: buffer[..n].to_vec() }),
                    Some(peer) => {
                        if let Err(e) = peer.received(id, &buffer[..n]) {
                            return e;
                        }
                    }
                }
            }
            Err(e) if waiting(&e) => {}
            Err(e) if e.kind() == ErrorKind::UnexpectedEof => return "closed by the server".into(),
            Err(e) => return e.to_string(),
        }
    }
}
