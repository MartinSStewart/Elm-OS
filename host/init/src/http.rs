//! HTTP requests for Elm: each one on its own short-lived thread, with ureq. HTTPS
//! goes through rustls (crypto from ring) and checks servers against Mozilla's CA
//! list, compiled in from the webpki-roots crate, so /init needs no OpenSSL and no
//! certificate files. `make refresh` updates both with `cargo update`.
//!
//!   Effect::Http { id, method, url, headers, body, timeoutMs }
//!   -> ToElm::HttpResponse { id, status, body }   any status, 404 included
//!
//! A body of protocol::BODY_INLINE_MAX bytes or more is written to the LargeData
//! directory on the data disk first (`store`), and the message names its file
//! (Body::Stored), so the message log doesn't hold it and Elm keeps it on the disk
//! (as a LargeData Bytes) until it's used.
//!   -> ToElm::HttpError { id, error: badUrl | timeout | network, message }
//!
//! Bodies both ways are bytes, as they are on the wire: nothing here reads them as text.

use protocol::{Body, HttpFailure, ToElm};
use std::io::{Read, Seek, Write};
use std::sync::{Arc, OnceLock};
use std::time::Duration;
use ureq::unversioned::resolver::DefaultResolver;
use ureq::unversioned::transport::{
    Buffers, ConnectProxyConnector, ConnectionDetails, Connector, Either, LazyBuffers, NextTimeout, TcpConnector, Transport,
    TransportAdapter,
};

use crate::elm;

pub use protocol::HttpRequest as Request;

/// Responses bigger than this fail rather than fill the memory, unless the request says it
/// takes longer ones (`HttpRequest::max_bytes`): those go to the disk as they come.
const MAX_BODY: u64 = 16 << 20;

fn agent() -> &'static ureq::Agent {
    static AGENT: OnceLock<ureq::Agent> = OnceLock::new();
    AGENT.get_or_init(|| {
        let config = ureq::Agent::config_builder().http_status_as_error(false).user_agent("ElmOS").build();
        // ureq's own steps, but for ours in place of its TLS.
        let connector = ().chain(ConnectProxyConnector::default()).chain(TcpConnector::default()).chain(TlsConnector);
        ureq::Agent::with_parts(config, connector, DefaultResolver::default())
    })
}

/// TLS for ureq, as its own RustlsConnector but for one thing: it says in the handshake that it
/// speaks HTTP/1.1 (ALPN), as browsers and curl do. ureq doesn't, and has no setting for it
/// (3.6). Reddit answers 403 to many addresses without it, since October 2026
/// (https://github.com/thanegill/pinboard-sync/issues/78).
///
/// ureq may change what is in `unversioned` in any release. Its own connector can come back
/// once it has ALPN (`says_http_1_1` below checks that).
#[derive(Debug)]
struct TlsConnector;

fn tls_config() -> Arc<rustls::ClientConfig> {
    static CONFIG: OnceLock<Arc<rustls::ClientConfig>> = OnceLock::new();
    CONFIG
        .get_or_init(|| {
            let mut config = (*crate::websocket::tls_config()).clone();
            config.alpn_protocols = vec![b"http/1.1".to_vec()];
            Arc::new(config)
        })
        .clone()
}

impl<In: Transport> Connector<In> for TlsConnector {
    type Out = Either<In, TlsTransport>;

    fn connect(&self, details: &ConnectionDetails, chained: Option<In>) -> Result<Option<Self::Out>, ureq::Error> {
        let Some(transport) = chained else {
            return Ok(None);
        };
        if !details.needs_tls() || transport.is_tls() {
            return Ok(Some(Either::A(transport)));
        }
        // An IPv6 address is in brackets in a URL.
        let host = details.uri.host().unwrap_or_default().trim_start_matches('[').trim_end_matches(']');
        let name = rustls::pki_types::ServerName::try_from(host.to_owned()).map_err(|_| ureq::Error::Tls("not a server's name"))?;
        let mut conn = rustls::ClientConnection::new(tls_config(), name)?;
        let mut sock = TransportAdapter::new(transport.boxed(), details.current_time.clone());
        sock.set_timeout(details.timeout);
        conn.complete_io(&mut sock)?;
        let buffers = LazyBuffers::new(details.config.input_buffer_size(), details.config.output_buffer_size());
        Ok(Some(Either::B(TlsTransport { buffers, stream: rustls::StreamOwned { conn, sock } })))
    }
}

struct TlsTransport {
    buffers: LazyBuffers,
    stream: rustls::StreamOwned<rustls::ClientConnection, TransportAdapter>,
}

impl Transport for TlsTransport {
    fn buffers(&mut self) -> &mut dyn Buffers {
        &mut self.buffers
    }

    fn transmit_output(&mut self, amount: usize, timeout: NextTimeout) -> Result<(), ureq::Error> {
        self.stream.get_mut().set_timeout(timeout);
        self.stream.write_all(&self.buffers.output()[..amount])?;
        Ok(())
    }

    fn await_input(&mut self, timeout: NextTimeout) -> Result<bool, ureq::Error> {
        self.stream.get_mut().set_timeout(timeout);
        let amount = self.stream.read(self.buffers.input_append_buf())?;
        self.buffers.input_appended(amount);
        Ok(amount > 0)
    }

    fn is_open(&mut self) -> bool {
        self.stream.get_mut().get_mut().is_open()
    }

    fn is_tls(&self) -> bool {
        true
    }
}

impl std::fmt::Debug for TlsTransport {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        f.write_str("TlsTransport")
    }
}

enum Failure {
    BadUrl(String),
    Timeout,
    Network(String),
}

fn run(req: &Request) -> Result<(u16, Body, u64), Failure> {
    let mut builder = ureq::http::Request::builder()
        .method(req.method.as_str())
        .uri(req.url.as_str());
    for (name, value) in &req.headers {
        builder = builder.header(name.as_str(), value.as_str());
    }
    let timeout = Duration::from_secs_f64(req.timeout_ms.unwrap_or(30_000.0).max(1.0) / 1000.0);
    let result = if req.body.is_empty() {
        let r = builder.body(()).map_err(|e| Failure::BadUrl(e.to_string()))?;
        agent().run(agent().configure_request(r).timeout_global(Some(timeout)).build())
    } else {
        let r = builder
            .body(req.body.clone())
            .map_err(|e| Failure::BadUrl(e.to_string()))?;
        agent().run(agent().configure_request(r).timeout_global(Some(timeout)).build())
    };
    let mut response = result.map_err(|e| match e {
        ureq::Error::BadUri(m) => Failure::BadUrl(m),
        ureq::Error::Http(e) => Failure::BadUrl(e.to_string()),
        ureq::Error::Timeout(_) => Failure::Timeout,
        e => Failure::Network(e.to_string()),
    })?;
    let status = response.status().as_u16();
    let failed = |e| match e {
        ureq::Error::Timeout(_) => Failure::Timeout,
        e => Failure::Network(e.to_string()),
    };
    let long = req.max_bytes.filter(|&most| most > MAX_BODY);
    if let Some((dir, most)) = crate::large_data_dir().zip(long) {
        let mut body = response.body_mut().with_config().limit(most).reader();
        let mut start = Vec::new();
        // An error from the reader is ureq's own, wrapped.
        let failed = |e: std::io::Error| failed(ureq::Error::from(e));
        (&mut body).take(MAX_BODY).read_to_end(&mut start).map_err(failed)?;
        if (start.len() as u64) < MAX_BODY {
            let len = start.len() as u64;
            return Ok((status, stored(start), len));
        }
        let (key, len) = store_long(&dir, &start, &mut body).map_err(failed)?;
        return Ok((status, Body::Stored { key }, len));
    }
    let body = response.body_mut().with_config().limit(MAX_BODY).read_to_vec().map_err(failed)?;
    let len = body.len() as u64;
    Ok((status, stored(body), len))
}

/// An address as the log shows it: without its query, which can be over a thousand letters long
/// (YouTube's), or hold a key.
fn logged(url: &str) -> &str {
    url.split(['?', '#']).next().unwrap_or(url)
}

pub fn request(req: Request) {
    elm::http_started(&req.id);
    std::thread::Builder::new()
        .name("http".into())
        .spawn(move || {
            let msg = match run(&req) {
                Ok((status, body, len)) => {
                    log!(
                        "http",
                        "{} {} -> {} ({} bytes)",
                        req.method,
                        logged(&req.url),
                        status,
                        len
                    );
                    ToElm::HttpResponse { id: req.id.clone(), status, body }
                }
                Err(f) => {
                    let (error, message) = match f {
                        Failure::BadUrl(m) => (HttpFailure::BadUrl, m),
                        Failure::Timeout => (HttpFailure::Timeout, "the server took too long".to_owned()),
                        Failure::Network(m) => (HttpFailure::Network, m),
                    };
                    log!("http", "{} {} failed: {:?} {}", req.method, logged(&req.url), error, message);
                    ToElm::HttpError { id: req.id.clone(), error, message }
                }
            };
            elm::send(&msg);
        })
        .ok();
}

/// The body as the message carries it: in a file of the LargeData directory if it is big
/// and there is a data disk (and the file could be written), otherwise as it is.
pub fn stored(body: Vec<u8>) -> Body {
    let Some(dir) = crate::large_data_dir().filter(|_| body.len() >= protocol::BODY_INLINE_MAX) else {
        return Body::Inline(body);
    };
    match store(&dir, &body) {
        Ok(key) => Body::Stored { key },
        Err(err) => {
            log!("http", "couldn't write a {}-byte body to the disk ({err}); sending it as it is", body.len());
            Body::Inline(body)
        }
    }
}

/// Writes the file eco's LargeData kernel would write for `body` as a LargeData Bytes
/// (Wire.encodeBytes: the length as Lamdera writes an Int, then the bytes), named by
/// the SHA-256 of what it holds: a temporary file, fsync, rename, fsync of the
/// directory, so it is on the disk before the message naming it is logged. Gives its
/// key for LargeData.stored, whose value hash Elm works out when it needs it.
fn store(dir: &std::path::Path, body: &[u8]) -> std::io::Result<String> {
    let mut data = wire_length(body.len());
    data.extend_from_slice(body);
    let sha: String = ring::digest::digest(&ring::digest::SHA256, &data)
        .as_ref()
        .iter()
        .map(|b| format!("{b:02x}"))
        .collect();
    let path = dir.join(&sha);
    if std::fs::metadata(&path).is_ok_and(|m| m.len() == data.len() as u64) {
        return Ok(format!("{sha}-h-0"));
    }
    std::fs::create_dir_all(dir)?;
    let tmp = dir.join(format!(".tmp-http-{sha}"));
    let mut f = std::fs::File::create(&tmp)?;
    f.write_all(&data)?;
    f.sync_all()?;
    drop(f);
    std::fs::rename(&tmp, &path)?;
    std::fs::File::open(dir)?.sync_all()?;
    Ok(format!("{sha}-h-0"))
}

/// The same as `store` for a file of `length` bytes that comes in parts.
pub fn store_parts(
    dir: &std::path::Path,
    length: u64,
    parts: impl Iterator<Item = Result<Vec<u8>, String>>,
) -> Result<String, String> {
    if 2 * length > u32::MAX as u64 {
        return Err(format!("{length} bytes can't be kept"));
    }
    let tmp = temporary(dir);
    let write = || {
        let failed = |e: std::io::Error| e.to_string();
        std::fs::create_dir_all(dir).map_err(failed)?;
        let mut f = std::fs::File::create(&tmp).map_err(failed)?;
        let mut sha = ring::digest::Context::new(&ring::digest::SHA256);
        let mut written = 0;
        let head = wire_length(length as usize);
        for data in std::iter::once(Ok(head.clone())).chain(parts) {
            let data = data?;
            sha.update(&data);
            f.write_all(&data).map_err(failed)?;
            written += data.len() as u64;
        }
        if written != head.len() as u64 + length {
            return Err("it isn't as long as it should be".to_owned());
        }
        f.sync_all().map_err(failed)?;
        drop(f);
        let sha: String = sha.finish().as_ref().iter().map(|b| format!("{b:02x}")).collect();
        std::fs::rename(&tmp, dir.join(&sha)).map_err(failed)?;
        std::fs::File::open(dir).and_then(|d| d.sync_all()).map_err(failed)?;
        Ok(format!("{sha}-h-0"))
    };
    let result = write();
    if result.is_err() {
        let _ = std::fs::remove_file(&tmp);
    }
    result
}

/// A name for a file that is still being written.
fn temporary(dir: &std::path::Path) -> std::path::PathBuf {
    static COUNT: std::sync::atomic::AtomicU64 = std::sync::atomic::AtomicU64::new(0);
    let n = COUNT.fetch_add(1, std::sync::atomic::Ordering::Relaxed);
    dir.join(format!(".tmp-http-long-{}-{n}", std::process::id()))
}

/// The same as `store` for a body too long to have in memory: `start`, then the `rest`. Gives its
/// length too.
fn store_long(dir: &std::path::Path, start: &[u8], rest: &mut impl Read) -> std::io::Result<(String, u64)> {
    std::fs::create_dir_all(dir)?;
    let tmp = temporary(dir);
    let result = write_long(dir, &tmp, start, rest);
    if result.is_err() {
        let _ = std::fs::remove_file(&tmp);
    }
    result
}

fn write_long(dir: &std::path::Path, tmp: &std::path::Path, start: &[u8], rest: &mut impl Read) -> std::io::Result<(String, u64)> {
    let mut f = std::fs::File::options().read(true).write(true).create(true).truncate(true).open(tmp)?;
    // The length goes first, and isn't known yet; any this long is written in 5 bytes.
    f.write_all(&[0; 5])?;
    f.write_all(start)?;
    let len = start.len() as u64 + std::io::copy(rest, &mut f)?;
    let head = wire_length(len as usize);
    if head.len() != 5 || 2 * len > u32::MAX as u64 {
        return Err(std::io::Error::other(format!("{len} bytes can't be kept")));
    }
    f.rewind()?;
    f.write_all(&head)?;
    f.rewind()?;
    let mut sha = ring::digest::Context::new(&ring::digest::SHA256);
    let mut buf = vec![0u8; 1 << 20];
    loop {
        let n = f.read(&mut buf)?;
        if n == 0 {
            break;
        }
        sha.update(&buf[..n]);
    }
    let sha: String = sha.finish().as_ref().iter().map(|b| format!("{b:02x}")).collect();
    f.sync_all()?;
    drop(f);
    std::fs::rename(tmp, dir.join(&sha))?;
    std::fs::File::open(dir)?.sync_all()?;
    Ok((format!("{sha}-h-0"), len))
}

/// A length as Wire.elm's encodeInt writes it (Lamdera's Int: zigzagged, then 1 to 5
/// bytes); bodies are at most 2 GiB (`write_long` checks), so never past 32 bits.
fn wire_length(len: usize) -> Vec<u8> {
    let n = 2 * len as u64;
    if n <= 215 {
        vec![n as u8]
    } else if n <= 9431 {
        vec![(216 + (n - 216) / 256) as u8, ((n - 216) % 256) as u8]
    } else if n < 65536 {
        vec![252, (n >> 8) as u8, n as u8]
    } else if n < 16_777_216 {
        vec![253, (n >> 16) as u8, (n >> 8) as u8, n as u8]
    } else {
        vec![254, (n >> 24) as u8, (n >> 16) as u8, (n >> 8) as u8, n as u8]
    }
}

#[cfg(test)]
mod tests {
    #[test]
    fn logged_addresses() {
        assert_eq!(super::logged("https://a.example/b/c?key=1&d=2#e"), "https://a.example/b/c");
        assert_eq!(super::logged("https://a.example/b"), "https://a.example/b");
    }

    /// What a server hears when a request's connection starts.
    #[test]
    fn says_http_1_1() {
        let listener = std::net::TcpListener::bind("127.0.0.1:0").unwrap();
        let url = format!("https://{}/", listener.local_addr().unwrap());
        let asked = std::thread::spawn(move || super::agent().get(&url).config().proxy(None).build().call().is_err());
        let (mut stream, _) = listener.accept().unwrap();
        let mut acceptor = rustls::server::Acceptor::default();
        let accepted = loop {
            acceptor.read_tls(&mut stream).unwrap();
            if let Some(accepted) = acceptor.accept().map_err(|(e, _)| e).unwrap() {
                break accepted;
            }
        };
        let protocols: Vec<Vec<u8>> =
            accepted.client_hello().alpn().into_iter().flatten().map(|name| name.to_vec()).collect();
        assert_eq!(protocols, [b"http/1.1"]);
        // It has no certificate to give, so the request fails.
        drop(stream);
        assert!(asked.join().unwrap());
    }

    /// A long body's file is the one `store` would write.
    #[test]
    fn long_bodies() {
        let dir = std::env::temp_dir().join(format!("elmos-http-test-{}", std::process::id()));
        let body: Vec<u8> = (0..9_000_000u32).map(|i| (i * 7 / 3) as u8).collect();
        let (key, len) = super::store_long(&dir, &body[..100], &mut &body[100..]).unwrap();
        assert_eq!(len, body.len() as u64);
        let written = std::fs::read(dir.join(key.trim_end_matches("-h-0"))).unwrap();
        assert_eq!(super::store(&dir, &body).unwrap(), key);
        assert!(written[..5] == super::wire_length(body.len()) && written[5..] == body);
        // As is one that comes in parts, if they are as long as they should be.
        let parts = || [&body[..5], &body[5..8_000_000], &body[8_000_000..]].map(|p| Ok(p.to_vec())).into_iter();
        assert_eq!(super::store_parts(&dir, body.len() as u64, parts()), Ok(key));
        assert!(super::store_parts(&dir, body.len() as u64 - 1, parts()).is_err());
        assert_eq!(std::fs::read_dir(&dir).unwrap().count(), 1);
        std::fs::remove_dir_all(&dir).unwrap();
    }

    #[test]
    fn wire_lengths() {
        assert_eq!(super::wire_length(0), vec![0]);
        assert_eq!(super::wire_length(107), vec![214]);
        assert_eq!(super::wire_length(108), vec![216, 0]);
        assert_eq!(super::wire_length(70_000), vec![253, 2, 34, 224]);
        assert_eq!(super::wire_length(16 << 20), vec![254, 2, 0, 0, 0]);
    }
}
