//! HTTP requests for Elm: each one on its own short-lived thread, with ureq. HTTPS
//! goes through rustls (crypto from ring) and checks servers against Mozilla's CA
//! list, compiled in from the webpki-roots crate, so /init needs no OpenSSL and no
//! certificate files. `make refresh` updates both with `cargo update`.
//!
//!   Effect::Http { id, method, url, headers, body, timeoutMs }
//!   -> ToElm::HttpResponse { id, status, body }   any status, 404 included
//!
//! A body of protocol::HTTP_BODY_INLINE_MAX bytes or more is written to the LargeData
//! directory on the data disk first (`store`), and the message names its file
//! (HttpBody::Stored), so the message log doesn't hold it and Elm keeps it on the disk
//! (as a LargeData Bytes) until it's used.
//!   -> ToElm::HttpError { id, error: badUrl | timeout | network, message }
//!
//! Bodies both ways are bytes, as they are on the wire: nothing here reads them as text.

use protocol::{HttpBody, HttpFailure, ToElm};
use std::io::Write;
use std::sync::OnceLock;
use std::time::Duration;

use crate::elm;

pub use protocol::HttpRequest as Request;

/// Responses bigger than this fail rather than fill the memory.
const MAX_BODY: u64 = 16 << 20;

fn agent() -> &'static ureq::Agent {
    static AGENT: OnceLock<ureq::Agent> = OnceLock::new();
    AGENT.get_or_init(|| {
        ureq::Agent::config_builder()
            .http_status_as_error(false)
            .user_agent("ElmOS")
            .build()
            .new_agent()
    })
}

enum Failure {
    BadUrl(String),
    Timeout,
    Network(String),
}

fn run(req: &Request) -> Result<(u16, Vec<u8>), Failure> {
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
    let body = response
        .body_mut()
        .with_config()
        .limit(MAX_BODY)
        .read_to_vec()
        .map_err(|e| match e {
            ureq::Error::Timeout(_) => Failure::Timeout,
            e => Failure::Network(e.to_string()),
        })?;
    Ok((status, body))
}

pub fn request(req: Request) {
    elm::http_started(&req.id);
    std::thread::Builder::new()
        .name("http".into())
        .spawn(move || {
            let msg = match run(&req) {
                Ok((status, body)) => {
                    log!(
                        "http",
                        "{} {} -> {} ({} bytes)",
                        req.method,
                        req.url,
                        status,
                        body.len()
                    );
                    ToElm::HttpResponse { id: req.id.clone(), status, body: stored(body) }
                }
                Err(f) => {
                    let (error, message) = match f {
                        Failure::BadUrl(m) => (HttpFailure::BadUrl, m),
                        Failure::Timeout => (HttpFailure::Timeout, "the server took too long".to_owned()),
                        Failure::Network(m) => (HttpFailure::Network, m),
                    };
                    log!("http", "{} {} failed: {:?} {}", req.method, req.url, error, message);
                    ToElm::HttpError { id: req.id.clone(), error, message }
                }
            };
            elm::send(&msg);
        })
        .ok();
}

/// The body as the message carries it: in a file of the LargeData directory if it is big
/// and there is a data disk (and the file could be written), otherwise as it is.
pub fn stored(body: Vec<u8>) -> HttpBody {
    let Some(dir) = crate::large_data_dir().filter(|_| body.len() >= protocol::HTTP_BODY_INLINE_MAX) else {
        return HttpBody::Inline(body);
    };
    match store(&dir, &body) {
        Ok(key) => HttpBody::Stored { key },
        Err(err) => {
            log!("http", "couldn't write a {}-byte body to the disk ({err}); sending it as it is", body.len());
            HttpBody::Inline(body)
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

/// A length as Wire.elm's encodeInt writes it (Lamdera's Int: zigzagged, then 1 to 5
/// bytes); bodies are at most MAX_BODY bytes, so never past 32 bits.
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
    fn wire_lengths() {
        assert_eq!(super::wire_length(0), vec![0]);
        assert_eq!(super::wire_length(107), vec![214]);
        assert_eq!(super::wire_length(108), vec![216, 0]);
        assert_eq!(super::wire_length(70_000), vec![253, 2, 34, 224]);
        assert_eq!(super::wire_length(16 << 20), vec![254, 2, 0, 0, 0]);
    }
}
