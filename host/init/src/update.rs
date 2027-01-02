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
//!      it must read the running build's Model: of the same types, or of those one of its
//!      versions was frozen with (the release's version-structures.gz). Otherwise it
//!      would start Elm OS afresh.
//!   4. Download its `elm.gz` (or `elm`, for a release from before there was one),
//!      check the program's SHA-256, and put it on the disk (programs.rs). If its Model's types
//!      are newer, also its `evergreen.gz`, the sources of the old versions, and compile the
//!      migration from the running build's (migration.rs), while that one still runs.
//!   5. Switch to it (elm::switch_to), which runs that migration, and goes back if any of it
//!      fails.
//!
//! A build made on this computer (build.rs, `local-...`) is left alone, so as not to drop
//! the edits it was made from, until Elm asks for the deployed build
//! (Effect::FollowDeployed, the Code app's button): then the thread checks at once, as
//! above, and tells Elm with a failed ToElm::Build if it couldn't switch. The History
//! app's button sends the same effect to check at once from any build.
//!
//! While a build is being made here, or once one runs that didn't when the check started,
//! the check stops without touching it (`Stop::Overtaken`).
//!
//! A build that can't be used is tried again only after a restart (or when asked for), and Elm
//! shows why (ToElm::UpdateRefused). A check that couldn't reach GitHub is only logged. Where
//! to look can be changed for the tests: ELMOS_UPDATE_API (https://api.github.com), ELMOS_UPDATE_DOWNLOAD
//! (https://github.com), ELMOS_UPDATE_REPO (MartinSStewart/Elm-OS), ELMOS_UPDATE_FIRST
//! and ELMOS_UPDATE_EVERY (seconds).

use std::collections::HashSet;
use std::io::Read;
use std::sync::{Condvar, Mutex, OnceLock};
use std::time::Duration;

use crate::{build, elm, migration, persist, programs};

/// The largest program the host takes (unzipped): only so that a wrong download can't fill the
/// disk. eco can't link a bigger one anyway (x86-64's small code model). The data partition has
/// room for two (scripts/make-data-image.sh). Hosts from before 2026-12-29 stop at 512 MiB, and a
/// bigger build reaches their computers only once the USB stick is flashed again.
const MAX_PROGRAM: u64 = 2 << 30;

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

/// Why a check ended without following the deployed build.
#[derive(Debug, PartialEq)]
enum Stop {
    Because(String),
    /// Build `name` is deployed and newer, but can't be used, for a reason that another check
    /// won't change: Elm says so on screen (`ToElm::UpdateRefused`), and it is given up on.
    Refused { name: String, why: String },
    /// A build is being made on this computer, or one runs now that didn't when the check
    /// started: it is newer than what the check was asked for.
    Overtaken,
}

impl From<String> for Stop {
    fn from(why: String) -> Stop {
        Stop::Because(why)
    }
}

impl From<&str> for Stop {
    fn from(why: &str) -> Stop {
        Stop::Because(why.to_owned())
    }
}

/// Stops the check if a build made here has overtaken it (`running` ran when it started).
fn not_overtaken(running: &programs::Build) -> Result<(), Stop> {
    if build::going() || elm::running_build() != *running {
        return Err(Stop::Overtaken);
    }
    Ok(())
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
        let why = match result {
            Ok(()) => Some("There's no deployed build to go back to.".to_owned()),
            Err(Stop::Because(why)) => {
                log!("update", "{why}");
                Some(why)
            }
            Err(Stop::Refused { name, why }) => {
                let text = format!("build {name} is deployed, but {why}");
                log!("update", "{text}");
                // Said once: from now on the check ends at given_up. The Code app shows it itself
                // if its button asked (follow_failed, below).
                if !(follow && is_local(&elm::running_build())) {
                    elm::send(&protocol::ToElm::UpdateRefused { build: name.clone(), why });
                }
                given_up.insert(name);
                Some(text)
            }
            Err(Stop::Overtaken) => {
                log!("update", "a build made here goes first: leaving the deployed build for the next check");
                None
            }
        };
        // Not when overtaken: Elm hears of that build now.
        if let Some(why) = why.filter(|_| follow && is_local(&elm::running_build())) {
            follow_failed(&why);
        }
        follow = wait(seconds("ELMOS_UPDATE_EVERY", 600));
    }
}

/// With `follow`, a build made on this computer is replaced too.
fn check(given_up: &mut HashSet<String>, follow: bool) -> Result<(), Stop> {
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
    not_overtaken(&running)?;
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
                return Err(format!("comparing deployed with this build's commit: {e}").into());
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
                return if follow { Err(why.into()) } else { Ok(()) };
            }
        }
    }

    // 3. Can we run it?
    let base = format!("{download}/{repo}/releases/download/build-{name}");
    let manifest_text = String::from_utf8(get(&format!("{base}/manifest.json"), 1 << 20)?)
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
        )
        .into());
    }
    let ours = Saved {
        local: is_local(&running),
        version: programs::model_version(&running),
        structure: programs::model_structure(&running),
    };
    let reader = Reader {
        version: manifest.get("modelVersion").and_then(|v| v.as_u64()),
        structure: manifest.get("modelStructure").and_then(|v| v.as_str()).map(str::to_owned),
    };
    let release_versions = || match get(&format!("{base}/version-structures.gz"), 16 << 20) {
        Ok(gz) => {
            let mut text = String::new();
            flate2::read::GzDecoder::new(&gz[..])
                .take(256 << 20)
                .read_to_string(&mut text)
                .map_err(|e| format!("unzipping build {name}'s version-structures.gz: {e}"))?;
            Ok(Some(text))
        }
        // A release from before there was one: the image's. A frozen version never
        // changes, so what it says of a version is true of the release's too.
        Err(e) if e.ends_with("status 404") => Ok(std::fs::read_to_string("/etc/elmos/version-structures").ok()),
        Err(e) => Err(e),
    };
    let refused = |why: String| Stop::Refused { name: name.to_owned(), why };
    // Fetched only when the types differ.
    let mut versions = None;
    let why_not = cannot_read(&ours, &reader, || {
        versions = release_versions()?;
        Ok(versions.clone())
    })?;
    if let Some(why) = why_not {
        return Err(refused(why));
    }
    // The version whose types the running build's Model is of, if the new one's are others.
    let migrate_from = match (&ours.structure, &versions) {
        (Some(saved), Some(versions)) => common::migration::structure_line(saved).and_then(|saved| {
            common::migration::frozen_structures(versions).filter(|(_, s)| *s == saved).map(|(version, _)| version).max()
        }),
        _ => None,
    };
    // Before the download, which is over 70 MB. (A release from before 2026-12-30 doesn't say.)
    if let Some(why) = manifest.get("elmBytes").and_then(|v| v.as_u64()).and_then(too_big) {
        return Err(refused(why));
    }
    let sha = manifest.get("elmSha256").and_then(|v| v.as_str()).ok_or("manifest.json has no elmSha256")?;
    let zipped = manifest.get("elmGz").and_then(|v| v.as_bool()) == Some(true);

    // 4. Download it, and switch.
    if !programs::exists(name) {
        // Room for it: only the running build stays.
        not_overtaken(&running)?;
        if !build::unless_going(|| programs::remove_all_but(&running)) {
            return Err(Stop::Overtaken);
        }
        log!("update", "downloading build {name}");
        // About a sixth of the size zipped (tools/release.sh).
        let download = get(&format!("{base}/{}", if zipped { "elm.gz" } else { "elm" }), MAX_PROGRAM)?;
        let asset_count = manifest.get("assets").and_then(|v| v.as_u64()).unwrap_or(0);
        if asset_count > 0 {
            let assets = assets(&get(&format!("{base}/assets.gz"), MAX_ASSETS)?, asset_count)
                .map_err(|e| refused(format!("its assets can't be read: {e}")))?;
            programs::install_assets(name, &assets).map_err(|e| refused(format!("its assets couldn't be saved: {e}")))?;
        }
        // Unzipped straight to the disk: the program is several times the size of the rest
        // of what the host keeps in memory.
        let program: Box<dyn Read> =
            if zipped { Box::new(flate2::read::GzDecoder::new(&download[..])) } else { Box::new(&download[..]) };
        programs::install_download(name, program, MAX_PROGRAM, sha, &manifest_text)
            .map_err(|e| refused(format!("it couldn't be saved: {e}")))?;
    }
    // Compiled while the running build still runs; it runs on that one's last save, in the switch.
    let migration = match migrate_from {
        Some(version) => {
            let gz = get(&format!("{base}/evergreen.gz"), 64 << 20)?;
            log!("update", "compiling the migration from version {version}");
            let js = migration::compile_archive(version, &gz)
                .map_err(|e| refused(format!("the migration of your saved data to it couldn't be compiled: {e}")))?;
            Some(js)
        }
        None => None,
    };
    programs::set_migration(name, migration.as_deref())
        .map_err(|e| refused(format!("the migration of your saved data couldn't be saved: {e}")))?;
    not_overtaken(&running)?;
    if !elm::switch_from(&running, name.to_owned()) && elm::running_build().as_deref() != Some(name) {
        not_overtaken(&running)?;
        build::unless_going(|| programs::remove_all_but(&running));
        return Err(refused(format!("it didn't start, so {} runs again", programs::describe(&running))));
    }
    Ok(())
}

/// Why a program of so many bytes isn't taken, if it isn't. This limit is in the host, which only
/// flashing changes.
fn too_big(bytes: u64) -> Option<String> {
    (bytes > MAX_PROGRAM).then(|| {
        format!(
            "its program is {} MiB, and this Elm OS takes at most {} MiB: flash the USB stick again to run it",
            bytes.div_ceil(1 << 20),
            MAX_PROGRAM >> 20
        )
    })
}

/// The Model the running build saves: its version, and its types (programs::model_structure).
struct Saved {
    local: bool,
    version: Option<u64>,
    structure: Option<String>,
}

/// The deployed build's Model, as its manifest has it.
struct Reader {
    version: Option<u64>,
    structure: Option<String>,
}

/// Why the deployed build can't read the running build's Model, and so would start Elm OS
/// afresh, if it can't. By the types (build::reads_model_of), not a local build's
/// typesChanged or its version number: before 2026-12-21 the flag could be wrong, and a
/// draft's number may be one a later commit froze with other types. `versions` gets the
/// types of each version the deployed build migrates from, only when they are needed.
fn cannot_read(
    ours: &Saved,
    reader: &Reader,
    versions: impl FnOnce() -> Result<Option<String>, String>,
) -> Result<Option<String>, String> {
    if let (Some(theirs), Some(ours)) = (reader.version, ours.version) {
        if theirs < ours {
            return Ok(Some(format!("its Model is version {theirs} and ours is {ours}: not going back")));
        }
    }
    let known = match (&ours.structure, &reader.structure) {
        (Some(saved), Some(reader)) => {
            if build::reads_model_of(reader, "", saved) {
                return Ok(None); // the very same types
            }
            versions()?.map(|versions| build::reads_model_of(reader, &versions, saved))
        }
        _ => None,
    };
    Ok(match known {
        Some(true) => None,
        Some(false) if !ours.local => Some("it can't read this build's Model, whose types no version has: not switching".into()),
        // A build from CI: its types are its version's.
        None if !ours.local => None,
        _ => Some("it can't read this build's Model, whose types were changed on this computer. Go back with the Git app instead: pick a commit and \"Go to this commit\", then Build and run, which makes a migration to its types.".into()),
    })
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
    for (name, bytes) in common::migration::unpack(&data)? {
        if name != "files.list" && hex(ring::digest::digest(&ring::digest::SHA256, bytes).as_ref()) != name {
            return Err(format!("{name} doesn't match its SHA-256"));
        }
        files.push((name, bytes.to_vec()));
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
            // A program is over 100 MB zipped, which a slow connection takes a while over.
            .timeout_global(Some(Duration::from_secs(1800)))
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

    fn saved(local: bool, version: u64, structure: &str) -> Saved {
        Saved { local, version: Some(version), structure: Some(format!("{version}\nstructure;{structure}\n")) }
    }

    fn reader(version: u64, structure: &str) -> Reader {
        Reader { version: Some(version), structure: Some(format!("{version}\nstructure;{structure}\n")) }
    }

    fn versions() -> Result<Option<String>, String> {
        Ok(Some("12 structure;old\n13 structure;new\n".into()))
    }

    #[test]
    fn going_back_goes_by_the_types() {
        let deployed = reader(13, "new");
        // The same types, and a version it migrates from: the list is only asked for then.
        assert_eq!(cannot_read(&saved(true, 13, "new"), &deployed, || panic!("not needed")), Ok(None));
        assert_eq!(cannot_read(&saved(true, 12, "old"), &deployed, versions), Ok(None));
        assert_eq!(cannot_read(&saved(false, 12, "old"), &deployed, versions), Ok(None));
        // Types of its own under the number of a version frozen with others.
        for version in [12, 13] {
            let why = cannot_read(&saved(true, version, "draft"), &deployed, versions).unwrap().unwrap();
            assert!(why.contains("changed on this computer"), "{why}");
        }
        assert!(cannot_read(&saved(false, 13, "draft"), &deployed, versions).unwrap().is_some());
        // Newer than the deployed build's.
        let why = cannot_read(&saved(true, 14, "newer"), &deployed, versions).unwrap().unwrap();
        assert!(why.contains("version 13 and ours is 14"), "{why}");
        // The types aren't known: only a build from CI is taken at its version's word.
        assert_eq!(cannot_read(&saved(false, 12, "old"), &deployed, || Ok(None)), Ok(None));
        assert!(cannot_read(&saved(true, 12, "old"), &deployed, || Ok(None)).unwrap().is_some());
        // The list couldn't be fetched: tried again at the next check.
        assert!(cannot_read(&saved(true, 12, "old"), &deployed, || Err("offline".into())).is_err());
    }

    fn sha(bytes: &[u8]) -> String {
        hex(ring::digest::digest(&ring::digest::SHA256, bytes).as_ref())
    }

    #[test]
    fn a_program_over_the_limit_says_to_flash() {
        assert_eq!(too_big(MAX_PROGRAM), None);
        let why = too_big(MAX_PROGRAM + 1).unwrap();
        assert!(why.contains("2049 MiB") && why.contains("at most 2048 MiB") && why.contains("flash"), "{why}");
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
