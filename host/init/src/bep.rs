//! Splits what a Syncthing device sends into messages, for tls_socket.rs: a Hello, and then
//! messages with a header before each, which says its type and whether it is packed with LZ4
//! (<https://docs.syncthing.net/specs/bep-v1.html>). What the messages say is Elm's to read
//! (Syncthing/Protocol.elm), but for the one with a part of a file in it: those bytes are most of
//! what comes, and go to the disk (parts.rs) without passing through Elm.

/// Longer messages break the connection. Syncthing sends lists of files in parts of up to about
/// a MB, and blocks are at most 16 MiB.
const MAX_MESSAGE: usize = 32 << 20;
const MAGIC: u32 = 0x2EA7_D90B;
/// The type of a Response, whose fields are the request's id, the data and an error code.
const RESPONSE: u64 = 4;

#[derive(Debug, PartialEq)]
pub enum Frame {
    Hello(Vec<u8>),
    Message { kind: u32, body: Vec<u8> },
    Response { request: u32, error: u32, data: Vec<u8> },
}

#[derive(Default)]
pub struct Reader {
    buffer: Vec<u8>,
    greeted: bool,
}

impl Reader {
    /// More bytes came: the messages they complete.
    pub fn feed(&mut self, bytes: &[u8]) -> Result<Vec<Frame>, String> {
        self.buffer.extend_from_slice(bytes);
        let mut frames = Vec::new();
        let mut at = 0;
        while let Some((frame, len)) = next(&self.buffer[at..], self.greeted)? {
            self.greeted = true;
            frames.push(frame);
            at += len;
        }
        self.buffer.drain(..at);
        Ok(frames)
    }
}

/// The message `b` starts with, if all of it is there, and how long it is.
fn next(b: &[u8], greeted: bool) -> Result<Option<(Frame, usize)>, String> {
    let u16_at = |at: usize| Some(u16::from_be_bytes(b.get(at..at + 2)?.try_into().ok()?) as usize);
    let u32_at = |at: usize| Some(u32::from_be_bytes(b.get(at..at + 4)?.try_into().ok()?));
    if !greeted {
        let Some(magic) = u32_at(0) else { return Ok(None) };
        if magic != MAGIC {
            return Err("it doesn't speak Syncthing's protocol".into());
        }
        let Some(len) = u16_at(4) else { return Ok(None) };
        return Ok(b.get(6..6 + len).map(|hello| (Frame::Hello(hello.to_vec()), 6 + len)));
    }
    let Some(header_len) = u16_at(0) else { return Ok(None) };
    let Some(len) = u32_at(2 + header_len) else { return Ok(None) };
    let len = len as usize;
    if len > MAX_MESSAGE {
        return Err("it sent too long a message".into());
    }
    let start = 2 + header_len + 4;
    let Some(body) = b.get(start..start + len) else { return Ok(None) };
    let broken = || "it sent a broken message".to_owned();
    let (mut kind, mut packed) = (0, false);
    fields(&b[2..2 + header_len], |field, value| match (field, value) {
        (1, Value::Number(n)) => kind = n,
        (2, Value::Number(n)) => packed = n != 0,
        _ => {}
    })
    .ok_or_else(broken)?;
    let body = if packed { unpack(body).ok_or_else(broken)? } else { body.to_vec() };
    let frame = if kind == RESPONSE {
        let (mut request, mut error, mut data) = (0, 0, 0..0);
        fields(&body, |field, value| match (field, value) {
            (1, Value::Number(n)) => request = n as u32,
            (2, Value::Data(range)) => data = range,
            (3, Value::Number(n)) => error = n as u32,
            _ => {}
        })
        .ok_or_else(broken)?;
        Frame::Response { request, error, data: body[data].to_vec() }
    } else {
        Frame::Message { kind: u32::try_from(kind).map_err(|_| broken())?, body }
    };
    Ok(Some((frame, start + len)))
}

enum Value {
    Number(u64),
    Data(std::ops::Range<usize>),
}

/// Goes through the fields of a Protocol Buffers message; None if it is broken.
fn fields(b: &[u8], mut each: impl FnMut(u64, Value)) -> Option<()> {
    let mut at = 0;
    while at < b.len() {
        let tag = varint(b, &mut at)?;
        match tag % 8 {
            0 => each(tag / 8, Value::Number(varint(b, &mut at)?)),
            1 => at = at.checked_add(8)?,
            2 => {
                let len = usize::try_from(varint(b, &mut at)?).ok()?;
                let end = at.checked_add(len).filter(|&end| end <= b.len())?;
                each(tag / 8, Value::Data(at..end));
                at = end;
            }
            5 => at = at.checked_add(4)?,
            _ => return None,
        }
    }
    (at == b.len()).then_some(())
}

fn varint(b: &[u8], at: &mut usize) -> Option<u64> {
    let mut n = 0u64;
    for shift in (0..64).step_by(7) {
        let byte = *b.get(*at)?;
        *at += 1;
        n |= u64::from(byte & 127) << shift;
        if byte < 128 {
            return Some(n);
        }
    }
    None
}

/// Unpacks an LZ4 block with its unpacked length before it
/// (<https://github.com/lz4/lz4/blob/dev/doc/lz4_Block_format.md>); None if it is broken.
fn unpack(b: &[u8]) -> Option<Vec<u8>> {
    let size = u32::from_be_bytes(b.get(..4)?.try_into().ok()?) as usize;
    if size > MAX_MESSAGE {
        return None;
    }
    // A length over 14 goes on in the bytes after, until one that isn't 255.
    fn length(b: &[u8], at: &mut usize, short: u8) -> Option<usize> {
        let mut n = short as usize;
        if short == 15 {
            loop {
                let more = *b.get(*at)?;
                *at += 1;
                n += more as usize;
                if more != 255 {
                    break;
                }
            }
        }
        Some(n)
    }
    let mut out = Vec::with_capacity(size);
    let mut at = 4;
    while at < b.len() {
        let token = b[at];
        at += 1;
        let plain = length(b, &mut at, token >> 4)?;
        out.extend_from_slice(b.get(at..at.checked_add(plain)?)?);
        at += plain;
        if at < b.len() {
            let back = u16::from_le_bytes(b.get(at..at + 2)?.try_into().ok()?) as usize;
            at += 2;
            let copied = length(b, &mut at, token & 15)? + 4;
            let from = out.len().checked_sub(back).filter(|_| back > 0)?;
            if out.len() + copied > size {
                return None;
            }
            // The copy can run into itself.
            for i in from..from + copied {
                out.push(out[i]);
            }
        }
        if out.len() > size {
            return None;
        }
    }
    (out.len() == size).then_some(out)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn message(header: &[u8], body: &[u8]) -> Vec<u8> {
        [&(header.len() as u16).to_be_bytes(), header, &(body.len() as u32).to_be_bytes(), body].concat()
    }

    fn hello(body: &[u8]) -> Vec<u8> {
        [&MAGIC.to_be_bytes()[..], &(body.len() as u16).to_be_bytes(), body].concat()
    }

    #[test]
    fn reads_messages_however_the_bytes_are_cut() {
        let packed = [&[0, 0, 0, 23][..], &[0x3B, 97, 98, 99, 3, 0, 0x50, 88, 89, 90, 49, 50]].concat();
        let stream = [
            hello(b"me"),
            message(&[8, 6], b""),
            message(&[8, 1, 16, 1], &packed),
            // A Response: id 300, "abc" and code 2.
            message(&[8, 4], &[8, 172, 2, 18, 3, 97, 98, 99, 24, 2]),
            message(&[], b"config"),
        ]
        .concat();
        let expected = vec![
            Frame::Hello(b"me".to_vec()),
            Frame::Message { kind: 6, body: vec![] },
            Frame::Message { kind: 1, body: b"abcabcabcabcabcabcXYZ12".to_vec() },
            Frame::Response { request: 300, error: 2, data: b"abc".to_vec() },
            Frame::Message { kind: 0, body: b"config".to_vec() },
        ];
        assert_eq!(Reader::default().feed(&stream).unwrap(), expected);
        let mut reader = Reader::default();
        let one_by_one: Vec<Frame> = stream.iter().flat_map(|&b| reader.feed(&[b]).unwrap()).collect();
        assert_eq!(one_by_one, expected);
    }

    #[test]
    fn refuses_what_is_broken() {
        assert!(Reader::default().feed(b"GET / HTTP/1.1").is_err());
        let after_hello = |bytes: Vec<u8>| Reader::default().feed(&[hello(b""), bytes].concat());
        // Too long, a data field longer than the message, and a field cut short.
        assert!(after_hello(vec![0, 0, 0xFF, 0, 0, 0]).is_err());
        assert!(after_hello(message(&[8, 4], &[18, 200, 1, 1])).is_err());
        assert!(after_hello(message(&[8, 4], &[8])).is_err());
    }

    #[test]
    fn unpacks_lz4() {
        let long = [&[0, 0, 1, 44, 0xF0, 255, 30][..], &[7; 300]].concat();
        assert_eq!(unpack(&long), Some(vec![7; 300]));
        // A copy from before the start, one of nothing, and more or less than it says.
        assert_eq!(unpack(&[0, 0, 0, 23, 0x3B, 97, 98, 99, 4, 0, 0x50, 88, 89, 90, 49, 50]), None);
        assert_eq!(unpack(&[0, 0, 0, 23, 0x3B, 97, 98, 99, 0, 0, 0x50, 88, 89, 90, 49, 50]), None);
        assert_eq!(unpack(&[0, 0, 0, 22, 0x3B, 97, 98, 99, 3, 0, 0x50, 88, 89, 90, 49, 50]), None);
        assert_eq!(unpack(&[0, 0, 0, 24, 0x3B, 97, 98, 99, 3, 0, 0x50, 88, 89, 90, 49, 50]), None);
        assert_eq!(unpack(&[0, 0]), None);
    }
}
