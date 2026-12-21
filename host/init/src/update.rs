//! Following the `deployed` branch: the newest build CI has tested and published
//! (.github/workflows/boot-test.yml, tools/release.sh). Only with ELMOS_UPDATES=1 on
//! the kernel command line, which the USB stick's has (the Makefile's USB_CMDLINE):
//! `make run` keeps running the build you made.
//!
//! A thread checks a little after the first frame, then every 10 minutes:
//!
//!   1. Which commit `deployed` is on (GitHub's API; the repository is public, so no
//!      token). If the running build is from that commit, there is nothing to do.
//!   2. If GitHub says the running build's commit is newer than `deployed` (CI hasn't
//!      finished with it yet) or on another line (a build from dev), nothing either.
//!   3. The release's manifest.json: its host version must be this host's
//!      (/etc/elmos/host-version), or the build needs the USB stick flashed again (Elm
//!      shows that: ToElm::ReflashNeeded); and
//!      its Model version mustn't be older than the running build's, since a Model
//!      can't be migrated backwards.
//!   4. Download its `elm.gz` (or `elm`, for a release from before there was one),
//!      check the program's SHA-256, put it on the disk (programs.rs), and
//!      switch to it (elm::switch_to), which goes back if it fails.
//!
//! A build made on this computer (build.rs, `local-...`) is left alone, so as not to drop
//! the edits it was made from, until Elm asks for the deployed build
//! (Effect::FollowDeployed, the Code app's button): then the thread checks at once, as
//! above, and tells Elm with a failed ToElm::Build if it couldn't switch. The History
//! app's button sends the same effect to check at once from any build.
//!
//! A build that can't be used is tried again only after a restart. Where to look can be
//! changed for the tests: ELMOS_UPDATE_API (https://api.github.com), ELMOS_UPDATE_DOWNLOAD
//! (https://github.com), ELMOS_UPDATE_REPO (MartinSStewart/Elm-OS), ELMOS_UPDATE_FIRST
//! and ELMOS_UPDATE_EVERY (seconds).

use std::collections::HashSet;
use std::io::Read;
use std::sync::{Condvar, Mutex, OnceLock};
use std::time::Duration;

use crate::{elm, persist, programs};

/// The largest program the host takes (unzipped). Hosts before this one stop at 64 MiB,
/// so a bigger build reaches a computer only once its USB stick is flashed again.
const MAX_PROGRAM: u64 = 256 << 20;

/// Starts the thread, once, if updates are on.
pub fn start() {
    static STARTED: OnceLock<()> = OnceLock::new();
    if std::env::var("ELMOS_UPDATES").as_deref() != Ok("1") || STARTED.set(()).is_err() {
        return;
    }
    std::thread::Builder::new()
        .name("update".into())
        .spawn(run)
        .ok();
}

fn setting(name: &str, default: &str) -> String {
    std::env::var(name).unwrap_or_else(|_| default.to_owned())
}

fn seconds(name: &str, default: u64) -> Duration {
    Duration::from_secs(std::env::var(name).ok().and_then(|v| v.parse().ok()).unwrap_or(default))
}

/// The step of the ToElm::Build that says Effect::FollowDeployed failed (Code.elm).
const FOLLOW_STEP: &str = "Going back to the deployed build";

/// Set by Effect::FollowDeployed until the thread takes it; WOKEN wakes the thread.
static FOLLOW: Mutex<bool> = Mutex::new(false);
static WOKEN: Condvar = Condvar::new();

/// Effect::FollowDeployed: check for the newest deployed build now, instead of at the next
/// check, and leave a build made on this computer for it.
pub fn follow_deployed() {
    if std::env::var("ELMOS_UPDATES").as_deref() != Ok("1") {
        return follow_failed(
            "This Elm OS doesn't follow the deployed builds: its kernel command line has no ELMOS_UPDATES=1 (the USB stick's has it, make run's hasn't).",
        );
    }
    *FOLLOW.lock().unwrap_or_else(|e| e.into_inner()) = true;
    WOKEN.notify_all();
}

fn follow_failed(why: &str) {
    log!("update", "not going back to the deployed build: {why}");
    elm::send(&protocol::ToElm::Build {
        status: protocol::BuildStatus::Failed { step: FOLLOW_STEP.into(), output: why.into() },
    });
}

fn is_local(build: &programs::Build) -> bool {
    build.as_deref().is_some_and(|n| n.starts_with("local-"))
}

/// The commit `running` is made from, without "-dirty": `mine` (programs::commit), or
/// for a build made on this computer, the one its manifest names ("<commit>-local").
fn base_commit(running: &programs::Build, mine: &str) -> String {
    let commit = if is_local(running) {
        programs::manifest_value(running, "commit").unwrap_or_default()
    } else {
        mine.to_owned()
    };
    let commit = commit.strip_suffix("-local").unwrap_or(&commit);
    commit.strip_suffix("-dirty").unwrap_or(commit).to_owned()
}

/// Sleeps for `how_long`, or until Effect::FollowDeployed; says which.
fn wait(how_long: Duration) -> bool {
    let follow = FOLLOW.lock().unwrap_or_else(|e| e.into_inner());
    let mut follow = WOKEN.wait_timeout_while(follow, how_long, |f| !*f).unwrap_or_else(|e| e.into_inner()).0;
    std::mem::take(&mut *follow)
}

fn run() {
    if !persist::wait_mounted() {
        log!("update", "no data disk: not following deployed builds");
        return;
    }
    let mut given_up = HashSet::new();
    let mut follow = wait(seconds("ELMOS_UPDATE_FIRST", 30));
    loop {
        if follow {
            // Asked for: whatever was given up on is worth another look.
            given_up.clear();
        }
        let result = check(&mut given_up, follow);
        if let Err(e) = &result {
            log!("update", "{e}");
        }
        if follow && is_local(&elm::running_build()) {
            follow_failed(&result.err().unwrap_or_else(|| "There's no deployed build to go back to.".into()));
        }
        follow = wait(seconds("ELMOS_UPDATE_EVERY", 600));
    }
}

/// With `follow`, a build made on this computer is replaced too.
fn check(given_up: &mut HashSet<String>, follow: bool) -> Result<(), String> {
    let api = setting("ELMOS_UPDATE_API", "https://api.github.com");
    let download = setting("ELMOS_UPDATE_DOWNLOAD", "https://github.com");
    let repo = setting("ELMOS_UPDATE_REPO", "MartinSStewart/Elm-OS");

    // 1. Where deployed is.
    let branch = get_json(&format!("{api}/repos/{repo}/branches/deployed"))?;
    let commit = branch
        .pointer("/commit/sha")
        .and_then(|v| v.as_str())
        .filter(|c| c.len() >= 12 && c.chars().all(|c| c.is_ascii_hexdigit()))
        .ok_or("GitHub's answer for the deployed branch has no commit")?;
    let name = &commit[..12];
    let running = elm::running_build();
    if is_local(&running) && !follow {
        // Made on this computer from edited code (build.rs): switching to the deployed
        // build would drop the edits from what runs, unless Elm asks for it.
        return Ok(());
    }
    if is_local(&running) && programs::manifest_bool(&running, "typesChanged") {
        // Its Model's types aren't any version's (a migration made here, build.rs): a
        // deployed build would start the Model afresh.
        return Err("This build was made here with Model types of its own, which the deployed build can't read. Go back with the History app instead: pick a commit and \"Go to this commit\", then Build and run, which makes a migration to its types.".into());
    }
    let mine = programs::commit(&running).unwrap_or_default();
    let clean = !mine.is_empty() && !mine.ends_with("-dirty") && mine.chars().all(|c| c.is_ascii_hexdigit());
    if clean && (commit.starts_with(&mine) || mine.starts_with(name)) {
        return Ok(()); // up to date
    }
    if given_up.contains(name) {
        if needs_flash(name) {
            // Again, for a program started since (it starts without the notice).
            elm::send(&protocol::ToElm::ReflashNeeded { build: name.to_owned() });
        }
        return Ok(());
    }

    // 2. Is ours newer, or on another line (a build from a branch such as dev, which
    //    `deployed` hasn't got yet)? Then it isn't ours to replace, and an older host's
    //    build isn't news either. A build made with uncommitted changes counts as its
    //    commit, and one made on this computer as the commit it was made from. (An
    //    unknown commit, such as one never pushed, is replaced.)
    let base = base_commit(&running, &mine);
    if !base.is_empty() && base.chars().all(|c| c.is_ascii_hexdigit()) {
        // Page 2 of one commit a page: GitHub lists the changed files on the first page
        // only, and with them the answer for a few weeks of commits passes get_json's
        // 1 MiB limit (1.4 MB for 94 commits on 2026-12-21). Then the comparison failed,
        // and a stick newer than deployed was told to reflash for an older build.
        let compared = get_json(&format!("{api}/repos/{repo}/compare/{commit}...{base}?per_page=1&page=2"));
        if let Err(e) = &compared {
            if !e.ends_with("status 404") {
                // Not "GitHub doesn't know our commit": try again at the next check,
                // rather than take deployed for newer.
                return Err(format!("comparing deployed with this build's commit: {e}"));
            }
        }
        if let Ok(compare) = compared {
            if let Some(status @ ("ahead" | "diverged")) = compare.get("status").and_then(|s| s.as_str()) {
                given_up.insert(name.to_owned());
                let why = if status == "ahead" {
                    format!("the deployed build {name} is older than {short}, which this build is made from: CI hasn't published anything newer yet", short = &base[..base.len().min(12)])
                } else {
                    format!("the deployed build {name} is on another line than {short}, which this build is made from", short = &base[..base.len().min(12)])
                };
                log!("update", "{why}: staying");
                return if follow { Err(why) } else { Ok(()) };
            }
        }
    }

    // 3. Can we run it?
    let base = format!("{download}/{repo}/releases/download/build-{name}");
    let manifest_text = String::from_utf8(get(&format!("{base}/manifest.json"), 1 << 16)?)
        .map_err(|_| "manifest.json isn't text")?;
    let manifest: serde_json::Value =
        serde_json::from_str(&manifest_text).map_err(|e| format!("manifest.json of build {name}: {e}"))?;
    let host_version = std::fs::read_to_string("/etc/elmos/host-version").unwrap_or_default();
    if manifest.get("hostVersion").and_then(|v| v.as_str()) != Some(host_version.trim()) {
        given_up.insert(name.to_owned());
        // On screen too, since this log goes nowhere a user sees on a real computer;
        // again at each check while it is the deployed build (see above).
        *NEEDS_FLASH.lock().unwrap_or_else(|e| e.into_inner()) = Some(name.to_owned());
        elm::send(&protocol::ToElm::ReflashNeeded { build: name.to_owned() });
        return Err(format!(
            "build {name} is deployed, but it changes the host: flash the USB stick again to run it"
        ));
    }
    let theirs = manifest.get("modelVersion").and_then(|v| v.as_u64());
    let ours = programs::model_version(&running);
    if let (Some(theirs), Some(ours)) = (theirs, ours) {
        if theirs < ours {
            given_up.insert(name.to_owned());
            return Err(format!(
                "build {name} is deployed, but its Model is version {theirs} and ours is {ours}: not going back"
            ));
        }
    }
    let sha = manifest.get("elmSha256").and_then(|v| v.as_str()).ok_or("manifest.json has no elmSha256")?;
    let zipped = manifest.get("elmGz").and_then(|v| v.as_bool()) == Some(true);

    // 4. Download it, and switch.
    if !programs::exists(name) {
        // Room for it: only the running build stays (a build is about 9 MB, and the
        // stick's data partition is 32 MiB).
        programs::remove_all_but(&running);
        log!("update", "downloading build {name}");
        let program = if zipped {
            // About a sixth of the size (tools/release.sh).
            let gz = get(&format!("{base}/elm.gz"), MAX_PROGRAM)?;
            let mut program = Vec::new();
            flate2::read::GzDecoder::new(&gz[..])
                .take(MAX_PROGRAM + 1)
                .read_to_end(&mut program)
                .map_err(|e| format!("unzipping build {name}'s elm.gz: {e}"))?;
            if program.len() as u64 > MAX_PROGRAM {
                return Err(format!("build {name}'s program is over {} MiB", MAX_PROGRAM >> 20));
            }
            program
        } else {
            get(&format!("{base}/elm"), MAX_PROGRAM)?
        };
        if hex(ring::digest::digest(&ring::digest::SHA256, &program).as_ref()) != sha {
            return Err(format!("build {name}'s elm doesn't match its manifest's SHA-256"));
        }
        let asset_count = manifest.get("assets").and_then(|v| v.as_u64()).unwrap_or(0);
        if asset_count > 0 {
            let assets = assets(&get(&format!("{base}/assets.gz"), MAX_ASSETS)?, asset_count)
                .map_err(|e| format!("build {name}'s assets.gz: {e}"))?;
            programs::install_assets(name, &assets).map_err(|e| format!("saving build {name}'s assets: {e}"))?;
        }
        programs::install(name, &program, &manifest_text).map_err(|e| format!("saving build {name}: {e}"))?;
    }
    if !elm::switch_to(name.to_owned()) && elm::running_build().as_deref() != Some(name) {
        given_up.insert(name.to_owned());
        programs::remove_all_but(&elm::running_build());
        return Err(format!("build {name} didn't start, so {} runs again", programs::describe(&elm::running_build())));
    }
    Ok(())
}

/// The files of a release's assets.gz (tools/release.sh), checked: `count` of them, each
/// named by its SHA-256 but the list of elm/assets/files (files.list).
fn assets(gz: &[u8], count: u64) -> Result<Vec<(String, Vec<u8>)>, String> {
    let mut data = Vec::new();
    flate2::read::GzDecoder::new(gz)
        .take(MAX_ASSETS + 1)
        .read_to_end(&mut data)
        .map_err(|e| format!("unzipping it: {e}"))?;
    if data.len() as u64 > MAX_ASSETS {
        return Err(format!("over {} MiB", MAX_ASSETS >> 20));
    }
    let mut files = Vec::new();
    let mut rest = &data[..];
    let take = |n: usize, rest: &mut &[u8]| -> Result<Vec<u8>, String> {
        if rest.len() < n {
            return Err("cut short".to_owned());
        }
        let (head, tail) = rest.split_at(n);
        *rest = tail;
        Ok(head.to_vec())
    };
    while !rest.is_empty() {
        let len = u32::from_be_bytes(take(4, &mut rest)?.try_into().unwrap_or_default()) as usize;
        let name = String::from_utf8(take(len, &mut rest)?).map_err(|_| "a name isn't text")?;
        let size = u64::from_be_bytes(take(8, &mut rest)?.try_into().unwrap_or_default());
        let bytes = take(usize::try_from(size).map_err(|_| "too big")?, &mut rest)?;
        if name != "files.list" && hex(ring::digest::digest(&ring::digest::SHA256, &bytes).as_ref()) != name {
            return Err(format!("{name} doesn't match its SHA-256"));
        }
        files.push((name, bytes));
    }
    if files.len() as u64 != count {
        return Err(format!("{} files, but its manifest says {count}", files.len()));
    }
    Ok(files)
}

/// The most a build's assets may unzip to.
const MAX_ASSETS: u64 = 512 << 20;

/// The last deployed build found to need the USB stick flashed again.
static NEEDS_FLASH: Mutex<Option<String>> = Mutex::new(None);

fn needs_flash(name: &str) -> bool {
    NEEDS_FLASH.lock().unwrap_or_else(|e| e.into_inner()).as_deref() == Some(name)
}

fn hex(bytes: &[u8]) -> String {
    bytes.iter().map(|b| format!("{b:02x}")).collect()
}

fn agent() -> &'static ureq::Agent {
    static AGENT: OnceLock<ureq::Agent> = OnceLock::new();
    AGENT.get_or_init(|| {
        ureq::Agent::config_builder()
            .http_status_as_error(false)
            .user_agent("ElmOS")
            .timeout_global(Some(Duration::from_secs(300)))
            .build()
            .new_agent()
    })
}

/// The body of a GET, up to `limit` bytes; an error unless the status is 200.
fn get(url: &str, limit: u64) -> Result<Vec<u8>, String> {
    let mut response = agent().get(url).call().map_err(|e| format!("{url}: {e}"))?;
    if response.status() != 200 {
        return Err(format!("{url}: status {}", response.status().as_u16()));
    }
    let mut body = Vec::new();
    response
        .body_mut()
        .with_config()
        .limit(limit)
        .reader()
        .read_to_end(&mut body)
        .map_err(|e| format!("{url}: {e}"))?;
    Ok(body)
}

fn get_json(url: &str) -> Result<serde_json::Value, String> {
    serde_json::from_slice(&get(url, 1 << 20)?).map_err(|e| format!("{url}: {e}"))
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::io::Write;

    fn gz(entries: &[(&str, &[u8])]) -> Vec<u8> {
        let mut raw = Vec::new();
        for (name, bytes) in entries {
            raw.extend((name.len() as u32).to_be_bytes());
            raw.extend(name.as_bytes());
            raw.extend((bytes.len() as u64).to_be_bytes());
            raw.extend(*bytes);
        }
        let mut z = flate2::write::GzEncoder::new(Vec::new(), flate2::Compression::default());
        z.write_all(&raw).unwrap();
        z.finish().unwrap()
    }

    fn sha(bytes: &[u8]) -> String {
        hex(ring::digest::digest(&ring::digest::SHA256, bytes).as_ref())
    }

    #[test]
    fn assets_are_read_and_checked() {
        let a = b"an asset".as_slice();
        let list = b"levels.bin abc\n".as_slice();
        let good = gz(&[(&sha(a), a), ("files.list", list)]);
        let files = assets(&good, 2).unwrap();
        assert_eq!(files, vec![(sha(a), a.to_vec()), ("files.list".to_owned(), list.to_vec())]);
        // A file whose name isn't its SHA-256, a wrong count, a file cut short.
        assert!(assets(&gz(&[("0000", a)]), 1).is_err());
        assert!(assets(&good, 3).is_err());
        let mut cut = Vec::new();
        flate2::read::GzDecoder::new(&good[..]).read_to_end(&mut cut).unwrap();
        cut.truncate(cut.len() - 3);
        let mut z = flate2::write::GzEncoder::new(Vec::new(), flate2::Compression::default());
        z.write_all(&cut).unwrap();
        assert!(assets(&z.finish().unwrap(), 2).is_err());
    }
}
