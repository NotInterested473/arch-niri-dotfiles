import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Services.Mpris
import qs.Common
import qs.Modules.Plugins

PluginComponent {
    id: root

    PanelWindow {
        id: win

        // ---------- plugin settings (Settings > Plugins > Media Island) ----------
        // a saved value, or the default below if it was never changed (so nothing looks different until you touch a slider)
        function cfg(key, def) {
            const d = root.pluginData
            return (d && d[key] !== undefined && d[key] !== null) ? d[key] : def
        }
        readonly property real compactScale: Math.max(0.5, Number(cfg("compactScale", 100)) / 100)
        readonly property real expandScale: Math.max(0.5, Number(cfg("expandScale", 100)) / 100)
        readonly property bool spinCookie: cfg("spinCookie", true) !== false
        // drifting "bubbles" of the hover view when there is no artwork (liquid glass)
        readonly property int bubbleCount: Math.max(1, Math.min(12, Math.round(Number(cfg("bubbleCount", 3)))))
        readonly property real bubbleScale: Math.max(0.2, Number(cfg("bubbleScale", 100)) / 100)
        readonly property real bubbleSpeed: Math.max(0.1, Number(cfg("bubbleSpeed", 100)) / 100)
        readonly property real bubbleOpacity: Math.max(0, Number(cfg("bubbleOpacity", 100)) / 100)
        readonly property real bubbleBlur: Math.max(0, Math.min(1, Number(cfg("bubbleBlur", 100)) / 100))
        readonly property bool bubbleSheen: cfg("bubbleSheen", true) !== false

        // ---------- tweakables ----------
        // compact pill = same size as a DMS level OSD (volume/brightness): osdLevelWidth + value reserve, buttonHeightS + 2*spacingS
        readonly property int compactW: Math.round((Number(thc("osdLevelWidth", 264)) + Number(thc("buttonHeightM", 48))) * compactScale)
        readonly property int compactH: Math.round((Number(thc("buttonHeightS", 40)) + 2 * Number(thc("spacingS", 8))) * compactScale)
        readonly property int baseFullW: 560        // the hover view is designed at this size and scaled as a whole
        readonly property int baseFullH: 270
        readonly property int fullW: Math.round(baseFullW * expandScale)
        readonly property int fullH: Math.round(baseFullH * expandScale)
        readonly property color defAccent: thc("primary", "#ffb4a2")
        readonly property color defTint: Qt.darker(thc("surfaceContainer", "#17191d"), 1.5)
        readonly property int hideDelayMs: Number(cfg("hideDelayMs", 250))      // tiny grace period after the media app/site closes (avoids flicker between tracks)
        readonly property int fadeMs: Number(cfg("fadeMs", 150))           // fade/slide speed when appearing or hiding

        // DMS on-screen display (volume, brightness, ...): the island steps aside while one is showing
        readonly property bool hideForOsd: cfg("hideForOsd", true) !== false
        readonly property string osdNamespace: "dms:osd"
        readonly property int osdPollMs: Math.max(50, Number(cfg("osdPollMs", 100)))   // how often to look for a volume/brightness popup (higher = lighter)
        readonly property real hideScale: Number(thc("popupEnterScale", 0.96)) || 0.96   // DMS popup enter/exit scale

        // expand/collapse motion (a spring: it follows your mouse in and out smoothly, even mid-animation)
        readonly property real springStiffness: 5.5 * Math.max(0.2, Number(cfg("expandSpeed", 100)) / 100) // higher = faster
        readonly property real springDamping: Math.min(1, 0.42 / Math.max(0.2, Number(cfg("bounciness", 100)) / 100))  // lower = bouncier, higher = calmer

        // ---- look: follows your DMS theme where it can (accent, font, corner radius) ----
        // corners + border, matched to the DMS dashboard island
        readonly property real bigR: 28            // island corner radius (equals the compact pill's half-height, so it morphs cleanly)
        readonly property real cardR: 20           // inner cards
        readonly property real tileR: 14
        // compact pill = the DMS OSD panel (flat surface, no artwork); the hover view adds a black frame with the artwork inside
        readonly property color osdSurfaceRaw: thc("surfaceContainer", "#1d2026")
        readonly property color osdSurface: Qt.rgba(osdSurfaceRaw.r, osdSurfaceRaw.g, osdSurfaceRaw.b, 1)   // fully solid, nothing shows through
        readonly property color noArtBase: "#2a2b30"            // hover background when the media has no thumbnail (dark grey)
        // true when the hover view has no artwork behind it (no thumbnail, generic icon, download / window cards):
        // it then becomes see-through liquid glass instead of a solid grey panel
        readonly property bool liquidBg: !(mode === "media" && artUrl !== "" && !artGeneric)
        readonly property color expandedBase: (mode === "media" && (artUrl === "" || artGeneric)) ? noArtBase
                                              : (thc("isLightMode", false) ? defTint : osdSurface)
        readonly property color compactText: thc("surfaceText", "#f2f2f5")
        readonly property color compactSubText: thc("surfaceVariantText", "#b8b0b0")
        readonly property real hoverBorderW: 3                   // thickness of the black frame in the hover view
        readonly property color hoverBorderColor: "#000000"      // solid black
        readonly property int artX: 25
        readonly property int cardX: 218
        readonly property int cardY: 52
        readonly property int cardW: 326
        readonly property int cardH: 202
        readonly property color cardBase: Qt.darker(thc("surfaceContainerHigh", "#1e2126"), 1.45)
        readonly property color cardColor: Qt.rgba(cardBase.r, cardBase.g, cardBase.b, 0.78)

        // Free Download Manager downloads
        readonly property var fdmDirs: [Quickshell.env("HOME") + "/Downloads"]   // folders FDM saves into (add more if needed)
        readonly property color dlAccent: "#6fd3a1"
        readonly property string fdmIcon: Quickshell.iconPath("org.freedownloadmanager.Manager", "folder-download")

        // cookie art
        readonly property int cookieLobes: 10       // number of scallops
        readonly property real cookieDepth: 0.07    // how deep the scallops are
        readonly property int cookieSpinMs: Math.round(Number(cfg("cookieSpinSec", 16)) * 1000)   // time for one full rotation

        // wavy progress bar
        readonly property real waveLength: 20
        readonly property real waveAmp: Number(cfg("waveAmp", 3))
        readonly property int wavePeriodMs: Number(cfg("wavePeriodMs", 900))     // wave travel speed (lower = faster)

        // icon paths (24x24 box)
        readonly property string pPlay:  "M8 5 L19 12 L8 19 Z"
        readonly property string pPause: "M7 5 H11 V19 H7 Z M13 5 H17 V19 H13 Z"
        readonly property string pPrev:  "M6 5 H8.5 V19 H6 Z M19 5 V19 L9.5 12 Z"
        readonly property string pNext:  "M15.5 5 H18 V19 H15.5 Z M5 5 L14.5 12 L5 19 Z"

        // ---------- state ----------
        // every live media player (ignore empty shells, e.g. the browser's player after you close a PWA/tab);
        // paused still counts, it only goes away when the app/site closes
        property var livePlayers: Mpris.players.values.filter(p =>
            p.playbackState !== MprisPlaybackState.Stopped && (titleOf(p) ?? "") !== "")

        // ---- niri windows (browsers expose ONE media player per process, so windows are told apart via niri) ----
        property var niriWindows: []
        property string niriWindowsText: ""
        property var mediaApps: ({})          // PWA app ids that have played media
        property var playedWins: ({})         // niri window ids that have played media; only these get a card (an idle, newly opened window doesn't)
        property var savedWins: []            // the same list as remembered from an earlier run (id + browser pid + app id)
        property var trackOwners: ({})        // "player|track" -> the window that track was playing in (so a track coming back after another window's media stopped goes to its own window)
        property var boundWins: ({})          // media player -> the PWA window its current track is playing in (when titles can't tell)
        property var savedBound: ({})
        property bool pendingTrackLearn: false
        property double islandPressAt: 0            // when play/pause was last pressed on the island itself (that says nothing about which window is in front)
        property bool pendingPlayStart: false       // the learn was triggered by someone pressing play (the window in front is where it was pressed)

        // the track title; players that send none (e.g. VLC with an untagged file) fall back to the file name from their URL
        function titleOf(p) {
            if (!p) return ""
            const t = p.trackTitle ?? ""
            if (t !== "") return t
            const u = (p.metadata && p.metadata["xesam:url"]) ? String(p.metadata["xesam:url"]) : ""
            if (u.indexOf("file://") !== 0) return ""
            var n = u.split("?")[0].split("/").pop()
            try { n = decodeURIComponent(n) } catch (e) {}
            return n.replace(/\.[A-Za-z0-9]{2,4}$/, "").replace(/^\.+/, "").trim()
        }
        function norm(s) { return (s ?? "").replace(/\s+/g, " ").trim().toLowerCase() }
        function mediaWinCount(pid) {          // how many web-app windows this browser process has
            var n = 0
            for (var i = 0; i < niriWindows.length; i++) if (niriWindows[i].pid === pid && isMediaApp(niriWindows[i].app_id)) n++
            return n
        }
        function winAlive(o) {
            if (!o) return false
            for (var i = 0; i < niriWindows.length; i++)
                if (niriWindows[i].id === o.id && niriWindows[i].pid === o.pid) return true
            return false
        }
        function pidOf(p) {                   // "org.mpris.MediaPlayer2.brave.instance2380" -> 2380
            const m = /instance[\d_]*?(\d+)$/.exec(p.dbusName ?? "")      // also Firefox-style "instance_1_2345"
            return m ? Number(m[1]) : -1
        }
        function isPwa(appId) {               // an installed web app of any browser
            const a = appId ?? ""
            return /-[a-p]{32}-/.test(a)                                    // Chromium PWAs (Brave, Chrome, Edge, Vivaldi, Opera, ...)
                || /^(brave|chrome|chromium|google-chrome|msedge|microsoft-edge|vivaldi|opera)[-_]\S+__\S*-\S+$/i.test(a)   // "Create shortcut" web apps
                || /^FFPWA-/i.test(a)                                       // Firefox PWAs
        }
        // does a window title (still) show this track? (title contains it, or shares most of its words)
        function titleMatches(winTitle, trackNorm) {
            const wt = norm(winTitle)
            if (trackNorm === "" || wt === "") return false
            if (wt.indexOf(trackNorm) >= 0) return true
            const tk = trackNorm.split(/[\s\-–—|:·•\/,.!?()\[\]【】「」]+/).filter(function (x) { return x.length >= 2 })
            if (tk.length < 2) return false
            var hit = 0
            for (var i = 0; i < tk.length; i++) if (wt.indexOf(tk[i]) >= 0) hit++
            return hit / tk.length >= 0.6
        }
        // is this window visibly still showing ANOTHER track of the same player? (e.g. the Aniwave window while YouTube plays)
        function showsOtherTrack(p, w) {
            const pk = (p.dbusName ?? "") + "|", mine = norm(titleOf(p)), me = pk + mine
            if (titleMatches(w.title, mine)) return false         // the title fits the current track too: can't be ruled out
            for (var k in trackOwners) {
                if (k === me || k.indexOf(pk) !== 0) continue
                const other = k.slice(pk.length)
                // a track that is just a similar title (another episode of the same show) says nothing about this window
                if (titleMatches(other, mine) || titleMatches(mine, other)) continue
                const o = trackOwners[k]
                if (o.id === w.id && o.pid === w.pid && titleMatches(w.title, other)) return true
            }
            return false
        }
        function isMediaApp(appId) { return isPwa(appId) && neverMediaApps.indexOf(appId) < 0 }
        function splitTitle(t) {              // "YouTube - Some video - YouTube" -> site + text
            const m = /^(.+?) - (.+) - \1$/.exec(t ?? "")
            return m ? { site: m[1], text: m[2] } : { site: "", text: t ?? "" }
        }
        // pause whatever is playing in that window's browser, then take the user to the window
        function switchToWindow(w) {
            if (!w) return
            for (var i = 0; i < livePlayers.length; i++) {
                var p = livePlayers[i]
                if (pidOf(p) === w.pid && p.isPlaying) p.pause()
            }
            focusWindow(w.id)
        }
        function focusWindow(id) {
            focusProc.target = id
            focusProc.running = false
            focusProc.running = true
        }
        // remember PWA apps whose window title contains the track the browser is reporting
        // which PWA windows of this player's browser are playing its track: those whose title contains the track title;
        // if none does (sites often use a slightly different title for the media), the window sharing most words with it
        function titleIds(p) {
            var out = {}
            const pid = pidOf(p)
            if (pid < 0 || !titleOf(p)) return out
            const t = norm(titleOf(p))
            var cands = []
            for (var i = 0; i < niriWindows.length; i++)
                if (niriWindows[i].pid === pid && isMediaApp(niriWindows[i].app_id)) cands.push(niriWindows[i])
            var any = false
            for (var j = 0; j < cands.length; j++)
                if (norm(cands[j].title).indexOf(t) >= 0) { out[cands[j].id] = true; any = true }
            if (!any) {
                const tk = t.split(/[\s\-\u2013\u2014|:\u00b7\u2022\/,.!?()\[\]\u3010\u3011\u300c\u300d]+/).filter(function (x) { return x.length >= 2 })
                if (tk.length >= 2) {
                    var best = null, bestR = 0.6 - 1e-9
                    for (var a = 0; a < cands.length; a++) {
                        const wt = norm(cands[a].title)
                        var hit = 0
                        for (var b = 0; b < tk.length; b++) if (wt.indexOf(tk[b]) >= 0) hit++
                        const r = hit / tk.length
                        if (r > bestR) { bestR = r; best = cands[a] }
                    }
                    if (best) out[best.id] = true
                }
            }
            // last resort: a segment of the window title (usually the site name, e.g. "AniKoto") appears in the media title
            var found = false
            for (var key in out) { found = true; break }
            if (!found) {
                var scores = [], top = 0
                for (var c = 0; c < cands.length; c++) {
                    const segs = norm(cands[c].title).split(/\s+[-\u2013\u2014|\u00b7\u2022]\s+/)
                    var m = 0
                    for (var q = 0; q < segs.length; q++)
                        if (segs[q].length >= 4 && t.indexOf(segs[q]) >= 0 && segs[q].length > m) m = segs[q].length
                    scores.push(m)
                    if (m > top) top = m
                }
                if (top > 0)
                    for (var r = 0; r < cands.length; r++) if (scores[r] === top) out[cands[r].id] = true
            }
            return out
        }
        // By elimination: of this browser's web-app windows, the ones still visibly showing some OTHER track are ruled out;
        // if exactly one window is left, the track is playing there (e.g. YouTube, whose window title is just "YouTube",
        // next to an Aniwave window that still shows its own episode). Not used when the previous track had just ended
        // (autoplay: the window title may lag behind) or when the track is visibly playing in an ordinary browser tab.
        function eliminate(p) {
            const pid = pidOf(p)
            if (pid < 0 || !titleOf(p)) return null
            if ((changeRatios[p.dbusName ?? ""] || 0) >= 0.9) return null
            const tn = norm(titleOf(p))
            var cands = []
            for (var i = 0; i < niriWindows.length; i++) {
                const w = niriWindows[i]
                if (w.pid !== pid) continue
                if (isMediaApp(w.app_id)) { if (!showsOtherTrack(p, w)) cands.push(w) }
                else if (!isPwa(w.app_id) && tn !== "" && norm(w.title).indexOf(tn) >= 0) return null
            }
            return cands.length === 1 ? cands[0] : null
        }
        // the window playing this player's track: found by title; failing that, the PWA window the user started it in
        // (browsers report ONE media player per process, so a site that doesn't put the track in its window title can't be matched any other way)
        function activeIds(p) {
            var out = titleIds(p)
            var any = false
            for (var key in out) { any = true; break }
            if (!any) {
                const ow = trackOwners[(p.dbusName ?? "") + "|" + norm(titleOf(p))]
                if (ow) for (var oi = 0; oi < niriWindows.length; oi++)
                    if (niriWindows[oi].id === ow.id && niriWindows[oi].pid === ow.pid && isMediaApp(niriWindows[oi].app_id)) { out[ow.id] = true; break }
            }
            for (var key1 in out) { any = true; break }
            if (!any) {
                const b = boundWins[p.dbusName ?? ""]
                if (b && (b.title === undefined ? mediaWinCount(pidOf(p)) === 1 : b.title === titleOf(p))) for (var i = 0; i < niriWindows.length; i++)
                    if (niriWindows[i].id === b.id && niriWindows[i].pid === b.pid) { out[b.id] = true; break }
            }
            for (var key2 in out) { any = true; break }
            if (!any) {
                // last resort: if this browser process has NO ordinary browser window (only PWA windows) and exactly one
                // media PWA window, the track can only be playing in that window (e.g. Crunchyroll, whose window title never
                // contains the episode name). Without this, the same window showed up twice: as a media card and as a
                // "switch to this window" card.
                const ppid = pidOf(p)
                if (ppid >= 0) {
                    var plain = 0, plainHit = false, pwas = []
                    const tnorm = norm(titleOf(p))
                    for (var q = 0; q < niriWindows.length; q++) {
                        const nw = niriWindows[q]
                        if (nw.pid !== ppid) continue
                        if (isMediaApp(nw.app_id)) pwas.push(nw)
                        else if (!isPwa(nw.app_id)) {
                            plain++
                            if (tnorm !== "" && norm(nw.title).indexOf(tnorm) >= 0) plainHit = true   // the track is visibly playing in an ordinary tab
                        }
                    }
                    if (plain === 0 && pwas.length === 1) out[pwas[0].id] = true
                    else if (!plainHit) {
                        // ordinary browser windows exist too: fall back to the PWA windows already known to have played
                        // media; if that is exactly one window, the track belongs to it
                        var known = []
                        for (var z = 0; z < pwas.length; z++) if (playedWins[pwas[z].id] && !showsOtherTrack(p, pwas[z])) known.push(pwas[z])
                        if (known.length === 1) out[known[0].id] = true
                        else { const el = eliminate(p); if (el) out[el.id] = true }
                    }
                }
            }
            return out
        }
        // trackEvent = the track just changed / started (niri's window list was refreshed for it)
        function learnApps(trackEvent, playStart) {
            var apps = {}, wins = {}, bound = {}, appsChanged = false, winsChanged = false, boundChanged = false
            for (var k in mediaApps) apps[k] = true
            for (var m in playedWins) wins[m] = true
            for (var bk in boundWins) bound[bk] = boundWins[bk]
            var owners = {}, ownersChanged = false
            for (var ok0 in trackOwners) owners[ok0] = trackOwners[ok0]
            // remembered from an earlier run: same window id, browser process and app
            for (var sv = 0; sv < savedWins.length; sv++)
                for (var sw = 0; sw < niriWindows.length; sw++) {
                    var cw = niriWindows[sw], ss = savedWins[sv]
                    if (cw.id === ss.id && cw.pid === ss.pid && cw.app_id === ss.app_id && isMediaApp(cw.app_id) && !wins[cw.id]) { wins[cw.id] = true; winsChanged = true }
                }
            for (var sk in savedBound) {
                var sb = savedBound[sk]
                if (bound[sk]) continue
                for (var sx = 0; sx < niriWindows.length; sx++) {
                    var nw = niriWindows[sx]
                    if (nw.id === sb.id && nw.pid === sb.pid && nw.app_id === sb.app_id && isMediaApp(nw.app_id)) {
                        bound[sk] = { id: sb.id, pid: sb.pid, app_id: sb.app_id }
                        boundChanged = true
                        break
                    }
                }
            }
            var focused = null
            for (var f = 0; f < niriWindows.length; f++) if (niriWindows[f].is_focused) { focused = niriWindows[f]; break }

            for (var i = 0; i < livePlayers.length; i++) {
                var p = livePlayers[i]
                var pid = pidOf(p)
                if (pid < 0 || !titleOf(p)) continue
                var pk = p.dbusName ?? ""
                var target = null
                var ti = titleIds(p)
                for (var j = 0; j < niriWindows.length; j++) {
                    var w = niriWindows[j]
                    if (!ti[w.id]) continue
                    if (!target) target = w
                    if (!apps[w.app_id]) { apps[w.app_id] = true; appsChanged = true }
                    if (!wins[w.id]) { wins[w.id] = true; winsChanged = true }        // this window is the one playing
                }
                if (!target && trackEvent && focused && focused.pid === pid && isMediaApp(focused.app_id)
                        && ((playStart && p.isPlaying)                    // play was pressed while this window was in front: it is playing here, whatever was remembered before
                            // it is playing, and the window in front is neither where it was remembered nor where it was last bound:
                            // the user started it HERE (this also corrects a wrong earlier guess, e.g. after a video had just ended in another window)
                            || (p.isPlaying
                                && !(owners[pk + "|" + norm(titleOf(p))] && owners[pk + "|" + norm(titleOf(p))].id === focused.id)
                                && !(bound[pk] && bound[pk].id === focused.id))
                            || (!((changeRatios[pk] || 0) >= 0.9)         // (not when the previous track had just ended: that's autoplay)
                                && !winAlive(owners[pk + "|" + norm(titleOf(p))])))) {   // (not when this track is already known: it is coming BACK after another window's media stopped)
                    // nothing in any title matches: the track changed while the user was in this PWA window, so they started it there
                    target = focused
                    if (!apps[target.app_id]) { apps[target.app_id] = true; appsChanged = true }
                    if (!wins[target.id]) { wins[target.id] = true; winsChanged = true }
                }
                if (!target && trackEvent && bound[pk] && bound[pk].title !== titleOf(p) && (changeRatios[pk] || 0) >= 0.9) {
                    // autoplay: the next track starts in the same window as the one that just ended
                    bound[pk] = { id: bound[pk].id, pid: bound[pk].pid, app_id: bound[pk].app_id, title: titleOf(p) }
                    boundChanged = true
                } else if (bound[pk] && bound[pk].title === undefined && mediaWinCount(pid) === 1) {      // restored from the cache file: tie it to the current track (only if there is just one web-app window to mean)
                    bound[pk] = { id: bound[pk].id, pid: bound[pk].pid, app_id: bound[pk].app_id, title: titleOf(p) }
                    boundChanged = true
                }
                if (!target) {
                    // still nothing: by elimination (the other windows are visibly showing other tracks)
                    const el = eliminate(p)
                    if (el) {
                        target = el
                        if (!apps[el.app_id]) { apps[el.app_id] = true; appsChanged = true }
                        if (!wins[el.id]) { wins[el.id] = true; winsChanged = true }
                    }
                }
                if (target && (!bound[pk] || bound[pk].id !== target.id || bound[pk].title !== titleOf(p))) {
                    bound[pk] = { id: target.id, pid: target.pid, app_id: target.app_id, title: titleOf(p) }
                    boundChanged = true
                }
                // remember which window this track belongs to
                var oWin = target
                if (!oWin && bound[pk] && bound[pk].title === titleOf(p))
                    for (var oq = 0; oq < niriWindows.length; oq++)
                        if (niriWindows[oq].id === bound[pk].id && niriWindows[oq].pid === bound[pk].pid) { oWin = niriWindows[oq]; break }
                if (oWin) {
                    var ownKey = pk + "|" + norm(titleOf(p))
                    if (!owners[ownKey] || owners[ownKey].id !== oWin.id || owners[ownKey].pid !== oWin.pid) {
                        owners[ownKey] = { id: oWin.id, pid: oWin.pid }
                        ownersChanged = true
                    }
                }
            }
            // forget windows that were closed
            if (niriWindows.length > 0) {
                for (var ok1 in owners) {
                    var oAlive = false
                    for (var on = 0; on < niriWindows.length; on++)
                        if (niriWindows[on].id === owners[ok1].id && niriWindows[on].pid === owners[ok1].pid) { oAlive = true; break }
                    if (!oAlive) { delete owners[ok1]; ownersChanged = true }
                }
                for (var key in wins) {
                    var alive = false
                    for (var n = 0; n < niriWindows.length; n++) if (String(niriWindows[n].id) === key) { alive = isMediaApp(niriWindows[n].app_id); break }
                    if (!alive) { delete wins[key]; winsChanged = true }
                }
                for (var bk2 in bound) {
                    var balive = false
                    for (var y = 0; y < niriWindows.length; y++)
                        if (niriWindows[y].id === bound[bk2].id && niriWindows[y].pid === bound[bk2].pid) { balive = isMediaApp(niriWindows[y].app_id); break }
                    if (!balive) { delete bound[bk2]; boundChanged = true }
                }
            }
            if (appsChanged) mediaApps = apps
            if (winsChanged) playedWins = wins
            if (boundChanged) boundWins = bound
            if (ownersChanged) trackOwners = owners
        }
        onNiriWindowsChanged: learnApps(false)
        onPlayedWinsChanged: savePlayed()
        onBoundWinsChanged: savePlayed()
        function savePlayed() {
            if (niriWindows.length === 0) return
            var arr = [], bd = {}
            for (var i = 0; i < niriWindows.length; i++) {
                var w = niriWindows[i]
                if (playedWins[w.id]) arr.push({ id: w.id, pid: w.pid, app_id: w.app_id })
            }
            for (var pk in boundWins) bd[pk] = { id: boundWins[pk].id, pid: boundWins[pk].pid, app_id: boundWins[pk].app_id }
            playedStore.setText(JSON.stringify({ wins: arr, bound: bd }))
        }
        function loadSaved(txt) {
            try {
                const o = JSON.parse(txt)
                if (Array.isArray(o)) { savedWins = o; savedBound = ({}) }
                else { savedWins = o.wins || []; savedBound = o.bound || ({}) }
            } catch (e) { savedWins = []; savedBound = ({}) }
            learnApps(false)
        }
        FileView {
            id: playedStore
            path: Quickshell.env("HOME") + "/.cache/media-island-played.json"
            printErrors: false
            onLoaded: win.loadSaved(playedStore.text())
        }
        onLivePlayersChanged: learnApps(false)

        // cards you can scroll through: the FDM download first (when there is one), then for every media
        // player one card per PWA window of that browser (or a single player card if it isn't a PWA window)
        property var cards: {
            const c = []
            for (var d = 0; d < dlList.length; d++)
                c.push({ key: "dl:" + dlList[d].path, type: "dl", dl: dlList[d], player: null, window: null })
            if (dlShowDone && dlDone)
                c.push({ key: "dl:done", type: "dl", player: null, window: null,
                         dl: { path: "", name: dlDone.name, total: dlDone.total, done: dlDone.total, speed: 0, finished: true, kind: "download" } })
            for (var i = 0; i < livePlayers.length; i++) {
                const p = livePlayers[i]
                const pk = p.dbusName ?? p.identity ?? i
                const pid = pidOf(p)
                const act = activeIds(p)
                const wins = pid < 0 ? [] : niriWindows.filter(w => w.pid === pid && isMediaApp(w.app_id)
                                                       && (act[w.id] || playedWins[w.id]))
                                                       .sort((a, b) => a.id - b.id)
                const group = []
                var anyActive = false
                for (var j = 0; j < wins.length; j++) {
                    const w = wins[j]
                    if (act[w.id]) {
                        anyActive = true
                        group.push({ key: "w:" + w.id, type: "media", player: p, window: w })
                    } else {
                        group.push({ key: "w:" + w.id, type: "window", player: null, window: w })
                    }
                }
                // the track is playing somewhere that isn't one of those windows (e.g. a normal browser tab)
                // (and then no "other window" cards for it: those only make sense next to a media card that lives in a PWA window.
                // Otherwise stale windows that once played something show up as duplicates, e.g. a YouTube PWA window next to a YouTube tab)
                if (!anyActive) { group.length = 0; group.push({ key: "m:" + pk, type: "media", player: p, window: null }) }
                for (var g = 0; g < group.length; g++) c.push(group[g])
            }
            return c
        }
        property string selKey: ""
        // The card you picked while hovering stays on the compact pill. Until you pick one (or the picked card disappears,
        // or a new download starts, which jumps to the front): FDM first, else the playing player, else any media card.
        readonly property int curIndex: {
            for (var i = 0; i < cards.length; i++) if (cards[i].key === selKey) return i
            for (var j = 0; j < cards.length; j++) if (cards[j].type === "dl") return j
            for (var k = 0; k < cards.length; k++) if (cards[k].type === "media" && cards[k].player && cards[k].player.isPlaying) return k
            for (var m = 0; m < cards.length; m++) if (cards[m].type === "media") return m      // paused: stay on the media card, not on an idle "other window" card
            return 0
        }
        readonly property var curCard: cards.length > 0 ? cards[curIndex] : null
        // key of the media card that is playing right now ("" if none)
        readonly property string playingKey: {
            for (var i = 0; i < cards.length; i++)
                if (cards[i].type === "media" && cards[i].player && cards[i].player.isPlaying) return cards[i].key
            return ""
        }
        // The compact pill follows the playing media: if it is sitting on a paused media card (or an idle "other window" card)
        // and something else starts playing, it moves there by itself. A download/FDM card is never replaced, and nothing
        // moves while the island is expanded (you may be browsing the cards).
        function followPlaying() {
            if (island.expanded || playingKey === "") return
            const cc = curCard
            if (!cc || cc.type === "dl" || cc.key === playingKey) return
            if (cc.type === "media" && cc.player && cc.player.isPlaying) return
            selKey = playingKey
        }
        onPlayingKeyChanged: followPlaying()
        function leaveWindowCard() {
            if (!curCard || curCard.type !== "window") return
            var first = ""
            for (var i = 0; i < cards.length; i++) {
                if (cards[i].type !== "media") continue
                if (cards[i].player && cards[i].player.isPlaying) { selKey = cards[i].key; return }
                if (first === "") first = cards[i].key
            }
            selKey = first      // "" (nothing selected) if there is no media card at all: falls back to the default order
        }

        // the player behind the visible media card (on the FDM card it just feeds the colour palette)
        property var player: (curCard && curCard.type === "media") ? curCard.player
                              : (livePlayers.length > 0 ? livePlayers[0] : null)
        property string artUrl: player?.trackArtUrl ?? ""

        // Browsers hand over their own logo when a page has no artwork. Spot that (by file name, or because it's a small
        // square icon rather than a real cover/thumbnail) so we can show the PWA's icon instead and keep the background black.
        // (file NAME only: the folder the browser saves artwork in can contain "brave"/"chromium" for every track, real ones included)
        readonly property bool artNameGeneric: /(product_logo|favicon|app[_-]?icon|^brave|^chrom)/i.test((artUrl.split("/").pop() || ""))
        readonly property bool artSizeGeneric: artProbe.status === Image.Ready
            && Math.max(artProbe.implicitWidth, artProbe.implicitHeight) <= 256
            && Math.abs(artProbe.implicitWidth - artProbe.implicitHeight) <= 6
        // PWAs that never have real artwork: add their app id here (see `niri msg windows`) to always use their icon + grey background
        readonly property var iconOnlyApps: []
        // PWAs that are never media windows (they never get a card, whatever is focused when a track starts). Claude is listed;
        // add other chat/tool apps by their app id (see `niri msg windows`)
        readonly property var neverMediaApps: [
            "brave-fmpnliohjhemenmnlpbfagaolkdacoja-Default",     // Claude (Brave)
            "chrome-cadlkienfkclaiaibeoongdcgmdikeeg-Default"     // ChatGPT (Chrome)
        ]
        readonly property bool iconOnly: curWindow !== null && curWindow !== undefined && iconOnlyApps.indexOf(curWindow.app_id) >= 0
        readonly property bool artGeneric: (artUrl !== "" && (artNameGeneric || artSizeGeneric)) || iconOnly
        // what the thumbnail shows: the real artwork, or the PWA's icon when the artwork is just the browser logo
        readonly property string thumbUrl: ((artGeneric || artUrl === "") && curWindow && winIcon !== "") ? winIcon : artUrl
        onThumbUrlChanged: refreshTimer.restart()
        property string trackKey: (titleOf(player)) + "|" + artUrl
        property bool hasMedia: livePlayers.length > 0
        property bool shown: false

        function selectIndex(i) { if (i >= 0 && i < cards.length) selKey = cards[i].key }
        function stepCard(d) {
            const n = cards.length
            if (n > 1) selectIndex((curIndex + d + n) % n)
        }
        onDlVisibleChanged: if (dlVisible) selKey = dlList.length > 0 ? "dl:" + dlList[0].path : "dl:done"   // a new download jumps to the front

        // shared scroll logic: several input routes feed it and the cooldown de-duplicates them
        property real wheelAcc: 0
        property double wheelLastEvt: 0
        property double wheelLastStep: 0
        function wheelDelta(dy) {
            const now = Date.now()
            if (now - wheelLastEvt < 3) return                 // same physical event arriving through both input routes
            if (now - wheelLastStep < 180) return              // one card per flick
            if (now - wheelLastEvt > 400) wheelAcc = 0         // new gesture
            wheelLastEvt = now
            wheelAcc += dy
            if (Math.abs(wheelAcc) >= 60) {
                stepCard(wheelAcc < 0 ? 1 : -1)
                wheelAcc = 0
                wheelLastStep = now
            }
        }

        // ---- Free Download Manager (watched through its in-progress *.fdmdownload files) ----
        property var dlState: ({})
        // FDM's live network speed: the bytes its TCP connections have received (from `ss`), per connection, over the last ~5 s.
        // -1 = not available (no ss, or FDM isn't using TCP, e.g. torrents): then the file's growth is used instead.
        property var netState: ({})
        property real netTotal: 0
        property var netHist: []
        property real netSpeed: -1
        property bool netReady: false             // the first look only records the connections; after that, new ones count in full
        function ingestNet(text) {
            const now = Date.now()
            const lines = text.split("\n")
            var next = {}, any = false, delta = 0
            for (var i = 0; i < lines.length; i++) {
                const ln = lines[i].trim()
                if (!ln) continue
                const sp = ln.lastIndexOf(" ")
                const key = ln.slice(0, sp), b = Number(ln.slice(sp + 1))
                if (sp < 0 || !(b >= 0)) continue
                any = true
                const pv = netState[key]
                if (pv !== undefined && b >= pv) delta += b - pv
                else if (netReady) delta += b             // a connection that opened since the last look (FDM reconnects often): all its bytes are new
                next[key] = b
            }
            netState = next
            if (!any) { netSpeed = -1; netHist = []; netReady = false; return }
            const wasReady = netReady
            netReady = true
            if (!wasReady) return                     // first look: baseline only
            netTotal += delta
            var h = netHist.slice()
            h.push([now, netTotal])
            while (h.length > 2 && now - h[0][0] > 5000) h.shift()
            netHist = h
            netSpeed = h.length > 1 ? (netTotal - h[0][1]) / ((now - h[0][0]) / 1000) : -1
        }
        property var dlList: []               // every download that is running right now, oldest first
        property bool dlShowDone: false
        property var dlDone: null
        readonly property int dlCount: dlList.length
        readonly property bool dlActive: dlList.length > 0
        readonly property bool dlVisible: dlActive || dlShowDone
        readonly property var dlView: (curCard && curCard.type === "dl") ? curCard.dl : null   // the download on the visible card
        readonly property bool dlCardActive: dlView !== null && !dlView.finished
        readonly property bool dlSI: false                      // FDM shows binary units (1 GB = 1024 MB)
        readonly property color taskAccent: dlAccent
        readonly property string dlIcon: fdmIcon
        readonly property string dlApp: "FDM"
        readonly property string dlHeader: dlCardActive ? "Downloading with" : "Finished in"
        readonly property real dlRatio: (dlView && dlView.total > 0) ? Math.min(1, dlView.done / dlView.total) : 0
        readonly property real dlEta: (dlView && (dlView.avg ?? dlView.speed) > 1024) ? (dlView.total - dlView.done) / (dlView.avg ?? dlView.speed) : -1

        // "dl" = the download card is showing, "media" = a player card is showing
        readonly property string mode: curCard ? curCard.type : "media"
        readonly property color tintNow: mode === "media" ? palTint : defTint
        readonly property color accentNow: mode === "dl" ? taskAccent : (mode === "media" ? palAccent : defAccent)

        // the "other window" card
        readonly property var curWindow: curCard ? curCard.window : null
        readonly property var winInfo: splitTitle(curWindow ? curWindow.title : "")
        readonly property string winTitle: winInfo.text
        // the app's real name from its desktop entry (installed PWAs have one, e.g. "Crunchyroll"); "" if there is none
        readonly property string winAppName: {
            if (!curWindow) return ""
            try {
                const id = curWindow.app_id
                const de = (typeof DesktopEntries.byId === "function" ? DesktopEntries.byId(id) : null)
                           || (typeof DesktopEntries.heuristicLookup === "function" ? DesktopEntries.heuristicLookup(id) : null)
                if (de && de.name) return de.name
            } catch (err) { }
            return winInfo.site
        }
        readonly property string winSite: winAppName !== "" ? winAppName : "Window"
        readonly property string winIcon: curWindow ? Quickshell.iconPath(curWindow.app_id, "video-x-generic") : ""

        property bool wanted: cards.length > 0
        property bool osdActive: false                        // a DMS OSD is on screen right now
        readonly property bool osdBlocking: hideForOsd && osdActive
        onWantedChanged: {
            if (wanted) { hideTimer.stop(); shown = !osdBlocking }
            else hideTimer.restart()
        }
        onOsdBlockingChanged: {
            if (osdBlocking) { hideTimer.stop(); shown = false }      // OSD appears: fade out straight away
            else if (wanted) shown = true                              // OSD gone: fade back in
        }
        property color palAccent: defAccent
        property color palTint: defTint
        Behavior on palAccent { ColorAnimation { duration: 400 } }
        Behavior on palTint { ColorAnimation { duration: 400 } }

        function fmt(s) {
            s = Math.max(0, Math.floor(s || 0))
            if (s >= 3600)
                return Math.floor(s / 3600) + ":" + String(Math.floor(s % 3600 / 60)).padStart(2, "0") + ":" + String(s % 60).padStart(2, "0")
            return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0")
        }

        // distance from the screen's top edge: the same formula DMS uses to place a top-centre OSD
        // (spacingM + the largest of: top bar, top dock, built-in island). With a bottom bar that is just spacingM.
        function osdTopInset() {
            if (typeof SettingsData === "undefined" || typeof Theme === "undefined") return 12
            var off = 0
            try {
                const dpr = screen ? screen.devicePixelRatio : 1
                const configs = SettingsData.barConfigs
                const defaultBar = SettingsData.getPrimaryBarConfig()
                if (configs && screen) {
                    for (var i = 0; i < configs.length; i++) {
                        const bc = configs[i]
                        if (!bc || !(bc.enabled ?? true) || !(bc.visible ?? true)) continue
                        if (SettingsData.isIslandBarConfig(bc)) continue
                        if (!SettingsData.barConfigCoversScreen(bc, screen)) continue
                        if ((bc.position ?? SettingsData.Position.Top) !== SettingsData.Position.Top) continue
                        const inner = bc.innerPadding ?? (defaultBar?.innerPadding ?? SettingsData.barInnerPaddingDefault)
                        const thickness = Theme.barThickness(inner, dpr)
                        const spacing = bc.spacing ?? (defaultBar?.spacing ?? 4)
                        const gap = bc.bottomGap ?? (defaultBar?.bottomGap ?? 0)
                        off = Math.max(off, thickness + spacing + gap)
                    }
                }
                off = Math.max(off, SettingsData.dockReservationForEdge(screen, "top"))
                off = Math.max(off, SettingsData.dankIslandEdgeOffset(screen, "top"))
            } catch (e) { }
            return Theme.spacingM + off
        }
        function osdPillTop() {
            const inset = osdTopInset()
            if (typeof Theme === "undefined") return inset
            try {
                const dpr = screen ? screen.devicePixelRatio : 1
                const snap = v => (typeof Theme.snap === "function") ? Theme.snap(v, dpr) : v
                const sb = Theme.elevationRenderPadding(Theme.elevationLevel2, Theme.elevationLightDirection,
                                                        Theme.spacingXS, Theme.spacingS, Theme.spacingL)
                if (!isFinite(sb)) return inset
                return Math.max(0, snap(snap(inset) - sb)) + sb
            } catch (e) { return inset }
        }
        readonly property real osdTop: Math.round(osdPillTop())

        // this screen's wallpaper as an image (a video wallpaper gives its extracted frame); "" if it is a plain colour
        function wallpaperFor() {
            try {
                if (typeof SessionData === "undefined" || !screen) return ""
                var path = SessionData.getMonitorWallpaper(screen.name)
                if (path && typeof VideoWallpaperService !== "undefined") path = VideoWallpaperService.imageFor(path) || path
                if (!path || path.charAt(0) === "#") return ""
                return path.charAt(0) === "/" ? "file://" + path : path
            } catch (e) { return "" }
        }
        readonly property string wallpaperSrc: wallpaperFor()

        // read a value from the DMS theme, with a fallback if this theme doesn't have it
        function thc(name, fb) {
            return (typeof Theme !== "undefined" && Theme[name] !== undefined && Theme[name] !== null) ? Theme[name] : fb
        }
        // si = decimal units (1 GB = 1000 MB), which is what Nautilus shows; FDM uses binary ones
        function fmtBytes(b, si) {
            const base = si ? 1000 : 1024
            const u = ["B", "KB", "MB", "GB", "TB"]
            var i = 0, v = b || 0
            while (v >= base && i < u.length - 1) { v /= base; i++ }
            const txt = si ? (i >= 2 ? v.toFixed(1) : Math.round(v)) : (i >= 3 ? v.toFixed(2) : i === 2 ? v.toFixed(1) : Math.round(v))
            return txt + " " + u[i]
        }
        function fmtSpeed(bps, si) { return bps < 1024 ? "—" : fmtBytes(bps, si) + "/s" }
        function fmtEta(sec) {
            if (!isFinite(sec) || sec <= 0) return "—"
            sec = Math.round(sec)
            const d = Math.floor(sec / 86400), h = Math.floor(sec % 86400 / 3600)
            const m = Math.floor(sec % 3600 / 60), s = sec % 60
            if (d > 0) return d + "d " + h + "h"
            if (h > 0) return h + "h " + m + "m"
            if (m > 0) return m + "m " + s + "s"
            return s + "s"
        }
        function pct(r) { return r < 0.1 ? (r * 100).toFixed(1) + "%" : Math.floor(r * 100) + "%" }

        // parse one scan: lines of "path|apparentBytes|blocks|blockSize"
        function ingest(text) {
            const now = Date.now()
            const next = {}
            const lines = text.split("\n")
            for (var i = 0; i < lines.length; i++) {
                var line = lines[i]
                if (!line) continue
                var parts = line.split("|")
                var bsz = Number(parts.pop()) || 512
                var blocks = Number(parts.pop())
                var total = Number(parts.pop())
                var path = parts.join("|")
                if (!path || !(total > 0)) continue
                var done = Math.min(total, blocks * bsz)       // bytes actually on disk ≈ bytes downloaded
                var prev = dlState[path]
                var e = prev ? prev : { hist: [], lastGrow: 0, start: now }
                if (prev && done > prev.done) e.lastGrow = now
                e.name = path.split("/").pop().replace(/\.fdmdownload$/, "")
                e.total = total
                e.done = done
                e.hist.push([now, done])
                while (e.hist.length > 2 && now - e.hist[0][0] > 60000) e.hist.shift()
                var h0 = e.hist[0]
                // avg: growth over the last minute (steady, used for the time left)
                e.avg = e.hist.length > 1 ? Math.max(0, (done - h0[1]) / ((now - h0[0]) / 1000)) : 0
                // speed: growth over the last ~6 s, like FDM's own live speed. FDM writes to the file in bursts, so between
                // bursts (nothing new in 6 s) it shows the one-minute average instead of dropping to nothing.
                var r0 = e.hist[e.hist.length - 1]
                for (var hi = e.hist.length - 2; hi >= 0; hi--) { if (now - e.hist[hi][0] > 6000) break; r0 = e.hist[hi] }
                var rs = r0[0] < now ? (done - r0[1]) / ((now - r0[0]) / 1000) : 0
                e.speed = rs > 0 ? rs : e.avg
                next[path] = e
            }
            // a download that was running and whose temp file vanished at ~100% just finished
            for (var p in dlState) {
                if (!next[p]) {
                    var old = dlState[p]
                    if (now - old.lastGrow < 8000 && old.total > 0 && old.done / old.total > 0.98) {
                        dlDone = { name: old.name, total: old.total, kind: "download" }
                        dlShowDone = true
                        doneTimer.restart()
                    }
                }
            }
            dlState = next
            var list = []
            for (var k in next) {
                var c = next[k]
                if (now - c.lastGrow < 8000)
                    list.push({ path: k, name: c.name, total: c.total, done: c.done, speed: c.speed, avg: c.avg, start: c.start, finished: false, kind: "download" })
            }
            list.sort(function (x, y) { return (x.start - y.start) || (x.path < y.path ? -1 : 1) })
            // one download running: show FDM's own live (network) speed when it is higher than what has reached the file so far
            if (list.length === 1 && netSpeed > list[0].speed) list[0].speed = netSpeed
            if (list.length > 0 || dlList.length > 0) dlList = list      // (an empty list stays untouched: avoids rebuilding `cards` every scan)
        }

        // sine wave polyline: w wide, h tall, wavelength wl, amplitude amp
        function wavePoints(w, h, wl, amp) {
            var pts = []
            for (var x = 0; x <= w; x += 2)
                pts.push(Qt.point(x, h / 2 + amp * Math.sin(2 * Math.PI * x / wl)))
            return pts
        }

        onTrackKeyChanged: { refreshTimer.restart(); learnApps(false) }
        property string titleKey: titleOf(player)
        readonly property double startedAt: Date.now()
        property var lastRatios: ({})         // per player: how far through its track it was a moment ago
        property var changeRatios: ({})       // the same, as it was when the track last changed
        property var lastPlaying: ({})        // per player: was it playing a second ago (to notice play being pressed)
        property var lastTitles: ({})         // per player: its track title a second ago (to notice track changes of players that aren't on show)
        onTitleKeyChanged: {
            if (titleKey === "" || Date.now() - startedAt < 4000) return      // ignore the first moments after the island loads
            changeRatios = lastRatios
            pendingTrackLearn = true
            if (!winScan.running) winScan.running = true
            learnRetry.restart()
        }
        // browsers update the window title a moment AFTER the media metadata: look once more shortly after a track change
        Timer {
            id: learnRetry
            interval: 700
            onTriggered: { win.pendingTrackLearn = true; if (!winScan.running) winScan.running = true }
        }
        Component.onCompleted: { shown = wanted && !osdBlocking; refreshTimer.restart() }

        // ---------- window ----------
        visible: shown || island.opacity > 0.01
        color: "transparent"
        anchors.top: true
        margins.top: osdTop
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Top          // hides under fullscreen windows
        WlrLayershell.namespace: "dms:plugins:media-island"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        implicitWidth: fullW + 80
        implicitHeight: fullH + 60
        mask: Region { item: island }              // empty area is click-through

        Timer {
            id: hideTimer
            interval: win.hideDelayMs
            onTriggered: win.shown = false
        }

        // ---------- FDM download scanner ----------
        // lists "path|apparentSize|blocks|blockSize" for every in-progress FDM file (also inside sub-folders, which is where torrent/magnet downloads go)
        Process {
            id: scan
            command: ["sh", "-c",
                      'for d in "$@"; do find "$d" -maxdepth 4 -type f -name "*.fdmdownload" -printf "%p|%s|%b|512\\n" 2>/dev/null; done',
                      "sh"].concat(win.fdmDirs)
            stdout: StdioCollector { onStreamFinished: win.ingest(this.text) }
        }
        // bytes received so far on every TCP connection of FDM, as "local-peer bytes" lines (needs `ss`; prints nothing if it can't)
        readonly property string netAwk: '{ l = tolower($0); if (l ~ /users:\\(\\("[^"]*(fdm|freedownload)/ && match($0, /bytes_received:[0-9]+/)) print $4 "-" $5, substr($0, RSTART + 15, RLENGTH - 15) }'
        Process {
            id: netScan
            command: ["sh", "-c", 'ss -tinpOH 2>/dev/null | awk "$1"', "sh", win.netAwk]
            stdout: StdioCollector { onStreamFinished: win.ingestNet(this.text) }
        }
        Timer {
            interval: win.dlActive ? 1000 : 4000
            repeat: true
            running: true
            triggeredOnStart: true
            onTriggered: {
                if (!scan.running) scan.running = true
                if (win.dlActive && !netScan.running) netScan.running = true
            }
        }
        Timer { id: doneTimer; interval: 5000; onTriggered: win.dlShowDone = false }

        // remembers how far through its track each player is, once a second (used to tell autoplay from a user starting something)
        Timer {
            interval: 1000
            repeat: true
            running: win.livePlayers.length > 0
            onTriggered: {
                var r = {}, pl = {}, tl = {}, started = false, changed = false
                for (var i = 0; i < win.livePlayers.length; i++) {
                    var p = win.livePlayers[i]
                    var kk = p.dbusName ?? ""
                    if (p.isPlaying) p.positionChanged()
                    r[kk] = (p.length > 0) ? p.position / p.length : 0
                    pl[kk] = p.isPlaying
                    tl[kk] = win.titleOf(p)
                    if (p.isPlaying && win.lastPlaying[kk] === false) started = true
                    if (tl[kk] !== "" && win.lastTitles[kk] !== undefined && win.lastTitles[kk] !== tl[kk]) changed = true
                }
                if ((started || changed) && Date.now() - win.startedAt > 4000) {      // play was pressed / the track changed: find out which window it is in
                    win.changeRatios = win.lastRatios
                    win.pendingTrackLearn = true
                    if (started && Date.now() - win.islandPressAt > 3000) win.pendingPlayStart = true
                    if (!winScan.running) winScan.running = true
                }
                win.lastPlaying = pl
                win.lastTitles = tl
                win.lastRatios = r
            }
        }

        // ---------- niri window list (to tell apart windows that share one browser media player) ----------
        Process {
            id: winScan
            command: ["niri", "msg", "--json", "windows"]
            stdout: StdioCollector {
                onStreamFinished: {
                    if (this.text !== win.niriWindowsText) {            // changed (otherwise skip, avoids needless rebuilds)
                        win.niriWindowsText = this.text
                        try { win.niriWindows = JSON.parse(this.text) } catch (e) { win.niriWindows = [] }
                    }
                    if (win.pendingTrackLearn) {
                        const ps = win.pendingPlayStart
                        win.pendingTrackLearn = false; win.pendingPlayStart = false
                        win.learnApps(true, ps)
                    }
                }
            }
        }
        readonly property bool needWindows: livePlayers.some(function (q) { return pidOf(q) >= 0 })   // only browser-style players need the window list
        Timer {
            interval: 3000
            repeat: true
            running: win.needWindows
            triggeredOnStart: true
            onTriggered: if (!winScan.running) winScan.running = true
        }

        // reads the artwork's natural size (used to tell real covers from small browser/app logos)
        Image {
            id: artProbe
            source: win.artUrl
            asynchronous: true
            cache: false
            visible: false
            width: 1; height: 1
        }

        // ---------- DMS popup (OSD) detector ----------
        // Asks niri for its layer windows and looks for any DMS on-screen display: volume, brightness, caps lock, mic... anything
        // whose name has "osd" as a word (dms:osd, dms:volume-osd, ...). Only runs while the island is showing.
        Process {
            id: osdScan
            command: ["niri", "msg", "--json", "layers"]
            stdout: StdioCollector {
                onStreamFinished: {
                    const on = /"namespace"\s*:\s*"(?:[^"]*[:_-])?osd(?:[:_-][^"]*)?"/i.test(this.text)
                    if (on !== win.osdActive) win.osdActive = on
                }
            }
        }
        Timer {
            interval: win.osdPollMs
            repeat: true
            running: win.hideForOsd && (win.wanted || win.osdActive)
            triggeredOnStart: true
            onTriggered: if (!osdScan.running) osdScan.running = true
        }

        // ---------- jump to a window ----------
        Process {
            id: focusProc
            property int target: -1
            command: ["niri", "msg", "action", "focus-window", "--id", String(target)]
            stderr: StdioCollector {
                onStreamFinished: if (this.text !== "") console.warn("[MediaIsland] focus-window error:", this.text)
            }
        }

        // ---------- reusable bits ----------
        // text that uses your DMS font
        component T: Text {
            font.family: (typeof SettingsData !== "undefined" && SettingsData.fontFamily) ? SettingsData.fontFamily : ""
        }

        component Glyph: Item {
            id: g
            property string path
            property color tint: "white"
            property real size: 18
            width: size; height: size
            Shape {
                width: 24; height: 24
                scale: g.size / 24
                transformOrigin: Item.TopLeft
                layer.enabled: true
                layer.samples: 4
                ShapePath {
                    fillColor: g.tint
                    strokeColor: "transparent"
                    PathSvg { path: g.path }
                }
            }
        }

        component IconButton: Item {
            id: ib
            property string path
            property color tint: "white"
            property color fill: "transparent"
            property real size: 16
            property real bw: 32
            property real bh: 32
            signal clicked()
            width: bw; height: bh
            opacity: enabled ? 1 : 0.35
            scale: area.pressed ? 0.95 : 1
            Behavior on scale { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }
            Rectangle {
                anchors.fill: parent
                radius: height / 2
                color: ib.fill
                opacity: area.containsMouse ? 1 : 0.8
            }
            Glyph { anchors.centerIn: parent; path: ib.path; tint: ib.tint; size: ib.size }
            MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; onClicked: ib.clicked() }
        }

        // album art cropped to a rotating cookie (scalloped circle)
        component CookieArt: Item {
            id: ca
            property string source
            property bool spinning: false
            property int lobes: 10
            property real depth: 0.07
            property int spinMs: 16000

            function cookiePoints(size, n, amp) {
                var pts = []
                var R = size / 2 / (1 + amp)
                var c = size / 2
                var steps = 480
                for (var i = 0; i <= steps; i++) {
                    var t = i / steps * Math.PI * 2
                    var r = R * (1 + amp * Math.cos(n * t))
                    pts.push(Qt.point(c + r * Math.cos(t), c + r * Math.sin(t)))
                }
                return pts
            }

            // placeholder when there is no art
            Rectangle {
                anchors.fill: parent
                anchors.margins: 6
                radius: width / 2
                color: "#22ffffff"
                visible: ci.status !== Image.Ready
            }

            // mask: the cookie shape, rotated inside its own layer
            Item {
                id: cm
                anchors.fill: parent
                visible: false
                layer.enabled: true
                layer.smooth: true
                layer.textureSize: Qt.size(width * 2, height * 2)
                Shape {
                    id: cookie
                    anchors.fill: parent
                    transformOrigin: Item.Center
                    ShapePath {
                        fillColor: "black"
                        strokeColor: "transparent"
                        PathPolyline { path: ca.cookiePoints(ca.width, ca.lobes, ca.depth) }
                    }
                    NumberAnimation on rotation {
                        from: 0; to: 360
                        duration: ca.spinMs
                        loops: Animation.Infinite
                        running: true
                        paused: !ca.spinning
                    }
                }
            }
            Image {
                id: ci
                anchors.fill: parent
                source: ca.source
                fillMode: Image.PreserveAspectCrop
                clip: true
                sourceSize: Qt.size(400, 400)
                asynchronous: true
                cache: false
                visible: false
            }
            MultiEffect {
                anchors.fill: parent
                source: ci
                autoPaddingEnabled: false
                maskEnabled: true
                maskSource: cm
                visible: ci.status === Image.Ready
            }
            T {
                anchors.centerIn: parent
                visible: ci.status !== Image.Ready
                text: "♪"
                color: "#80ffffff"
                font.pixelSize: parent.width * 0.4
            }
        }

        // page dots: the active one stretches into a pill (click a dot to jump)
        component CardDots: Item {
            id: cd
            property int count: 0
            property int current: 0
            property bool vertical: false
            property color accent: "white"
            signal picked(int i)
            visible: count > 1
            width: vertical ? 10 : dotsRow.implicitWidth + 4
            height: vertical ? dotsCol.implicitHeight + 4 : 10

            Component {
                id: dotComp
                Rectangle {
                    required property int index
                    readonly property bool active: index === cd.current
                    width: cd.vertical ? 6 : (active ? 16 : 6)
                    height: cd.vertical ? (active ? 16 : 6) : 6
                    radius: 3
                    color: cd.accent
                    opacity: active ? 1 : 0.35
                    Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                    Behavior on height { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                    Behavior on opacity { NumberAnimation { duration: 180 } }
                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -4
                        onClicked: cd.picked(index)
                    }
                }
            }
            Row {
                id: dotsRow
                visible: !cd.vertical
                x: 2; y: 2
                spacing: 6
                Repeater { model: cd.count; delegate: dotComp }
            }
            Column {
                id: dotsCol
                visible: cd.vertical
                x: 2; y: 2
                spacing: 6
                Repeater { model: cd.count; delegate: dotComp }
            }
        }

        // circular progress ring with the app icon and percentage in the middle
        component DlRing: Item {
            id: dr
            property real ratio: 0
            property color accent: "#6fd3a1"
            property string icon
            property string label
            readonly property real sw: 10
            Shape {
                anchors.fill: parent
                layer.enabled: true
                layer.samples: 4
                ShapePath {
                    strokeColor: "#30ffffff"
                    strokeWidth: dr.sw
                    fillColor: "transparent"
                    PathAngleArc {
                        centerX: dr.width / 2; centerY: dr.height / 2
                        radiusX: dr.width / 2 - dr.sw / 2 - 2; radiusY: dr.height / 2 - dr.sw / 2 - 2
                        startAngle: -90; sweepAngle: 359.9
                    }
                }
                ShapePath {
                    strokeColor: dr.accent
                    strokeWidth: dr.sw
                    fillColor: "transparent"
                    capStyle: ShapePath.RoundCap
                    PathAngleArc {
                        centerX: dr.width / 2; centerY: dr.height / 2
                        radiusX: dr.width / 2 - dr.sw / 2 - 2; radiusY: dr.height / 2 - dr.sw / 2 - 2
                        startAngle: -90; sweepAngle: 360 * Math.min(1, Math.max(0, dr.ratio))
                    }
                }
            }
            Image {
                width: 64; height: 64
                anchors.horizontalCenter: parent.horizontalCenter
                y: parent.height * 0.5 - 56
                source: dr.icon
                sourceSize: Qt.size(128, 128)
                fillMode: Image.PreserveAspectFit
                smooth: true
            }
            T {
                anchors.horizontalCenter: parent.horizontalCenter
                y: parent.height * 0.5 + 12
                text: dr.label
                color: "white"
                font.pixelSize: 28
                font.bold: true
            }
        }

        // wavy progress bar (played part is a moving wave, rest is a straight line)
        component WaveBar: Item {
            id: wb
            property real ratio: 0
            property color accent: "white"
            property bool running: true
            property real waveLength: 20
            property real waveAmp: 3
            property int periodMs: 900
            readonly property real playedW: width * ratio
            height: 18

            function points(w, h, wl, amp) {
                var pts = []
                for (var x = 0; x <= w; x += 2)
                    pts.push(Qt.point(x, h / 2 + amp * Math.sin(2 * Math.PI * x / wl)))
                return pts
            }

            Rectangle {
                x: wb.playedW
                width: wb.width - wb.playedW
                height: 4; radius: 2
                anchors.verticalCenter: parent.verticalCenter
                color: "#40ffffff"
            }
            Item {
                width: wb.playedW
                height: wb.height
                clip: true
                Shape {
                    width: wb.width + wb.waveLength
                    height: wb.height
                    layer.enabled: true
                    layer.samples: 4
                    ShapePath {
                        strokeColor: wb.accent
                        strokeWidth: 4
                        fillColor: "transparent"
                        capStyle: ShapePath.RoundCap
                        joinStyle: ShapePath.RoundJoin
                        PathPolyline { path: wb.points(wb.width + wb.waveLength, wb.height, wb.waveLength, wb.waveAmp) }
                    }
                    NumberAnimation on x {
                        from: 0; to: -wb.waveLength
                        duration: wb.periodMs
                        loops: Animation.Infinite
                        running: true
                        paused: !wb.running
                    }
                }
            }
            Rectangle {
                width: 12; height: 12; radius: 6
                anchors.verticalCenter: parent.verticalCenter
                x: wb.playedW - 6
                color: wb.accent
            }
        }

        // small rounded-square thumbnail (compact pill)
        component RoundArt: Item {
            id: ra
            property string source
            property real radius: 12

            // placeholder when there is no art
            Rectangle {
                anchors.fill: parent
                radius: ra.radius
                color: "#22ffffff"
                visible: ri.status !== Image.Ready
            }
            Item {
                id: rm
                anchors.fill: parent
                visible: false
                layer.enabled: true
                layer.smooth: true
                layer.mipmap: true
                layer.textureSize: Qt.size(width * 3, height * 3)
                Rectangle { anchors.fill: parent; radius: ra.radius; color: "black" }
            }
            Image {
                id: ri
                anchors.fill: parent
                source: ra.source
                fillMode: Image.PreserveAspectCrop
                clip: true
                sourceSize: Qt.size(160, 160)
                asynchronous: true
                cache: false
                visible: false
            }
            MultiEffect {
                anchors.fill: parent
                source: ri
                autoPaddingEnabled: false
                maskEnabled: true
                maskSource: rm
                visible: ri.status === Image.Ready
            }
            Rectangle {
                anchors.fill: parent
                radius: ra.radius
                color: "transparent"
                border.width: 1
                border.color: "#38ffffff"
            }
            T {
                anchors.centerIn: parent
                visible: ri.status !== Image.Ready
                text: "♪"
                color: "#80ffffff"
                font.pixelSize: parent.width * 0.45
            }
        }

        // endless one-direction ticker; only scrolls when the text is wider than its box
        component Marquee: Item {
            id: mq
            property string text
            property color color: "white"
            property real pixelSize: 15
            property bool bold: false
            property bool center: false
            property bool paused: false      // freezes the ticker in place (resumes from the same spot)
            property real gap: 40            // space between the two copies of the title
            property real msPerPx: 25        // scroll speed (lower = faster)
            property int pauseMs: 1500       // rest before each pass

            clip: true
            implicitHeight: label.implicitHeight
            readonly property real textW: label.implicitWidth
            readonly property bool scrolling: textW > width
            readonly property real cycle: textW + gap

            function reset() {
                row.x = (!scrolling && center) ? (width - textW) / 2 : 0
                if (anim.running) { anim.restart(); if (mq.paused) anim.pause() }   // a restart would otherwise un-pause it
            }
            onTextChanged: reset()
            onScrollingChanged: reset()
            onWidthChanged: reset()
            onTextWChanged: reset()
            onVisibleChanged: if (visible) reset()
            Component.onCompleted: reset()

            Row {
                id: row
                spacing: mq.gap
                T {
                    id: label
                    text: mq.text
                    color: mq.color
                    font.pixelSize: mq.pixelSize
                    font.bold: mq.bold
                }
                T {
                    visible: mq.scrolling
                    text: mq.text
                    color: mq.color
                    font.pixelSize: mq.pixelSize
                    font.bold: mq.bold
                }
            }
            SequentialAnimation {
                id: anim
                running: mq.scrolling && mq.visible
                paused: mq.paused
                onRunningChanged: if (running && mq.paused) pause()     // (re)started while paused (e.g. the pill showing again): stay frozen
                loops: Animation.Infinite
                PauseAnimation { duration: mq.pauseMs }
                NumberAnimation {
                    target: row
                    property: "x"
                    from: 0
                    to: -mq.cycle
                    duration: Math.max(1, mq.cycle * mq.msPerPx)
                    easing.type: Easing.Linear
                }
            }
        }

        // ---------- soft shadow under the island ----------
        // (a few stacked translucent rounded rectangles: looks soft but costs almost nothing, unlike a blurred shadow)
        Item {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.topMargin: island.anchors.topMargin
            width: island.width; height: island.height
            opacity: island.opacity
            Repeater {
                model: 5
                delegate: Rectangle {
                    required property int index
                    readonly property real m: index * 4 + 2
                    anchors.fill: parent
                    anchors.leftMargin: -m
                    anchors.rightMargin: -m
                    anchors.topMargin: 8 - m
                    anchors.bottomMargin: -(m + 8)
                    radius: island.r + m
                    color: "black"
                    opacity: 0.12 - index * 0.022
                }
            }
        }

        // ---------- the island ----------
        Item {
            id: island
            clip: true
            property bool expanded: false
            // a "switch to this window" card has no controls, so it never stays on the compact pill: when the island collapses
            // while it is selected, go back to a media card (the playing one if there is one)
            onExpandedChanged: if (!expanded) win.leaveWindowCard()
            property real r: expanded ? win.bigR : win.compactH / 2
            readonly property real expandT: Math.max(0, Math.min(1, (width - win.compactW) / Math.max(1, win.fullW - win.compactW)))
            readonly property real bw: win.hoverBorderW * expandT

            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.topMargin: 0
            transformOrigin: Item.Top
            scale: win.shown ? 1 : win.hideScale
            opacity: win.shown ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: win.osdBlocking ? Math.min(win.fadeMs, 40) : win.fadeMs } }   // (near-instant when a popup is coming)
            Behavior on scale { NumberAnimation { duration: win.osdBlocking ? Math.min(win.fadeMs, 40) : win.fadeMs; easing.type: Easing.OutCubic } }
            width: expanded ? win.fullW : win.compactW
            height: expanded ? win.fullH : win.compactH

            Behavior on width  { SpringAnimation { spring: win.springStiffness; damping: win.springDamping; epsilon: 0.25 } }
            Behavior on height { SpringAnimation { spring: win.springStiffness; damping: win.springDamping; epsilon: 0.25 } }
            Behavior on r      { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

            HoverHandler {
                onHoveredChanged: {
                    if (hovered) { collapseTimer.stop(); island.expanded = true }
                    else collapseTimer.restart()
                }
            }
            Timer { id: collapseTimer; interval: 140; onTriggered: island.expanded = false }

            // flip through the cards: scroll anywhere over the island (down = next, up = previous).
            // Two scroll routes feed the same logic, because input handling differs between setups.
            WheelHandler {
                onWheel: event => {
                    win.wheelDelta(event.angleDelta.y !== 0 ? event.angleDelta.y : event.pixelDelta.y * 3)
                }
            }
            MouseArea {
                id: wheelCatcher
                anchors.fill: parent
                z: 100
                acceptedButtons: Qt.NoButton           // accepts no clicks, so they reach the controls below
                onWheel: wheel => {
                    win.wheelDelta(wheel.angleDelta.y !== 0 ? wheel.angleDelta.y : wheel.pixelDelta.y * 3)
                    wheel.accepted = true
                }
            }
            // click fallback: right-click = next card, middle-click = previous card
            MouseArea {
                anchors.fill: parent
                z: 99
                acceptedButtons: Qt.RightButton | Qt.MiddleButton
                onClicked: mouse => {
                    win.stepCard(mouse.button === Qt.RightButton ? 1 : -1)
                }
            }

            // --- background ---
            // compact: frosted glass, i.e. the part of your wallpaper behind the island, blurred, under a translucent tint (like the DMS OSD).
            // The wallpaper is decoded tiny and stretched, which gives a smooth blur for free.
            // hover: a solid panel, then the artwork and the black frame fade in.
            Rectangle { anchors.fill: parent; radius: island.r; color: win.osdSurface; visible: wallImg.status !== Image.Ready }   // fallback
            Item {
                id: glassHost
                anchors.fill: parent
                clip: true
                visible: false
                Image {
                    id: wallImg
                    width: win.screen ? win.screen.width : 1920
                    height: win.screen ? win.screen.height : 1080
                    x: -((width - island.width) / 2)          // the island sits centred on the screen...
                    y: -win.osdTop                             // ...win.osdTop px from its top edge
                    source: win.wallpaperSrc
                    fillMode: Image.PreserveAspectCrop
                    sourceSize.width: 256
                    asynchronous: true
                    smooth: true
                }
            }
            Item {
                id: glassMask
                anchors.fill: parent
                visible: false
                layer.enabled: true
                layer.smooth: true
                Rectangle { anchors.fill: parent; radius: island.r; color: "black" }
            }
            MultiEffect {
                anchors.fill: parent
                source: glassHost
                visible: wallImg.status === Image.Ready && (win.liquidBg || island.expandT < 0.99)
                opacity: win.liquidBg ? 1 : 1 - island.expandT
                autoPaddingEnabled: false
                maskEnabled: true
                maskSource: glassMask
                saturation: 0.3
            }
            Rectangle {
                anchors.fill: parent
                radius: island.r
                color: Qt.rgba(win.osdSurfaceRaw.r, win.osdSurfaceRaw.g, win.osdSurfaceRaw.b, 0.58)
                opacity: wallImg.status === Image.Ready ? (win.liquidBg ? 1 : 1 - island.expandT) : 0
            }
            Rectangle {
                anchors.fill: parent; radius: island.r; color: win.expandedBase
                // with no wallpaper to show through there is nothing to be see-through to, so the solid panel stays as the fallback
                opacity: island.expandT * ((win.liquidBg && wallImg.status === Image.Ready) ? 0 : 1)
            }

            // liquid glass (hover view, when there is no artwork): soft blobs of the accent colour drift and merge slowly
            // over the blurred wallpaper, with a faint sheen on top. Only animates while it is visible.
            Item {
                id: liquidHost
                anchors.fill: parent
                visible: false
                // drawn at half size (the blur hides the difference): about 4x less GPU work for the blur
                layer.enabled: win.liquidBg
                layer.smooth: true
                layer.textureSize: Qt.size(Math.max(1, Math.round(win.fullW / 2)), Math.max(1, Math.round(win.fullH / 2)))
                property real t: 0
                NumberAnimation on t {
                    from: 0; to: Math.PI * 2; duration: Math.round(16000 / win.bubbleSpeed); loops: Animation.Infinite
                    running: win.liquidBg && island.expandT > 0.01
                }
                property color c0: win.accentNow          // (not readonly: a Behavior cannot be attached to a readonly property, which stops the whole file from loading)
                readonly property color c1: Qt.hsla((Math.max(0, c0.hslHue) + 0.08) % 1, Math.min(1, c0.hslSaturation + 0.1), Math.min(0.75, c0.hslLightness + 0.05), 1)
                readonly property color c2: Qt.hsla((Math.max(0, c0.hslHue) + 0.92) % 1, c0.hslSaturation, c0.hslLightness, 1)
                Behavior on c0 { ColorAnimation { duration: 500 } }
                Rectangle {      // soft sheen along the top (masked to the island's rounded shape by the effect below)
                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                    height: parent.height * 0.5
                    visible: win.bubbleSheen
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: "#55ffffff" }
                        GradientStop { position: 1.0; color: "#00ffffff" }
                    }
                }
                // the bubbles: the first three are the original ones; any more get their own size, spot and drift from the index
                Repeater {
                    model: win.bubbleCount
                    delegate: Rectangle {
                        readonly property int n: index
                        readonly property bool base: n < 3
                        function fr(v) { return v - Math.floor(v) }
                        readonly property real sizeF: base ? [1.25, 1.0, 0.85][n] : 0.7 + 0.5 * fr(n * 0.618034)
                        readonly property real alpha: base ? [0.75, 0.65, 0.6][n] : 0.55
                        readonly property color col: [liquidHost.c0, liquidHost.c1, liquidHost.c2][n % 3]
                        readonly property real cx: base ? [0.28, 0.68, 0.50][n] : 0.15 + 0.7 * fr(n * 0.381966 + 0.2)
                        readonly property real ax: base ? [0.26, 0.24, 0.30][n] : 0.14 + 0.14 * fr(n * 0.7071)
                        readonly property real cy: base ? [0.45, 0.50, 0.50][n] : 0.25 + 0.5 * fr(n * 0.754877 + 0.3)
                        readonly property real ay: base ? [0.30, 0.32, 0.34][n] : 0.2 + 0.15 * fr(n * 0.5772)
                        readonly property int fx: base ? [1, 2, 3][n] : 1 + (n % 3)              // whole numbers, so the drift loops without a jump
                        readonly property int fy: base ? [2, 1, 1][n] : 1 + ((n + 1) % 3)
                        readonly property real px: base ? [0, 1.3 + Math.PI / 2, 0.7][n] : n * 2.399963
                        readonly property real py: base ? [Math.PI / 2, 2.1, 4.0 + Math.PI / 2][n] : n * 1.618
                        width: island.height * sizeF * win.bubbleScale; height: width; radius: width / 2
                        color: Qt.alpha(col, alpha)
                        x: liquidHost.width * (cx + ax * Math.sin(liquidHost.t * fx + px)) - width / 2
                        y: liquidHost.height * (cy + ay * Math.sin(liquidHost.t * fy + py)) - height / 2
                    }
                }
            }
            MultiEffect {
                anchors.fill: parent
                source: liquidHost
                visible: win.liquidBg && island.expandT > 0.01
                opacity: island.expandT * Math.min(1, 0.55 * win.bubbleOpacity)
                autoPaddingEnabled: false
                blurEnabled: true
                blurMax: 32
                blur: win.bubbleBlur
                maskEnabled: true
                maskSource: glassMask
                saturation: 0.2
            }
            Rectangle {      // glass sheen + rim light
                anchors.fill: parent
                radius: island.r
                visible: win.liquidBg && island.expandT > 0.01
                opacity: island.expandT
                color: "transparent"
                border.width: 1
                border.color: "#26ffffff"
            }

            // artwork (hover view only), kept inside the frame. The image is decoded tiny and stretched, which gives a
            // smooth "blur" for free (a real blur shader would be recomputed on every frame of the animation).
            Item {
                id: bgMask
                anchors.fill: parent
                visible: false
                layer.enabled: true
                layer.smooth: true
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: island.bw
                    radius: Math.max(0, island.r - island.bw)
                    color: "black"
                }
            }
            Image {
                id: bgImg
                anchors.fill: parent
                source: (win.mode === "media" && !win.artGeneric) ? win.artUrl : ""
                fillMode: Image.PreserveAspectCrop
                sourceSize: Qt.size(96, 96)
                smooth: true
                asynchronous: true
                cache: false
                visible: false
            }
            MultiEffect {
                anchors.fill: parent
                source: bgImg
                opacity: island.expandT
                visible: bgImg.status === Image.Ready && island.expandT > 0.01
                autoPaddingEnabled: false
                maskEnabled: true
                maskSource: bgMask
                saturation: 0.5
                brightness: 0
            }
            Rectangle {
                anchors.fill: parent
                anchors.margins: island.bw
                radius: Math.max(0, island.r - island.bw)
                color: Qt.rgba(win.tintNow.r, win.tintNow.g, win.tintNow.b, 0.45)
                opacity: island.expandT
                visible: bgImg.status === Image.Ready && island.expandT > 0.01
            }
            // black frame around the island in the hover view
            Rectangle {
                anchors.fill: parent
                radius: island.r
                color: "transparent"
                border.width: island.bw
                border.color: win.hoverBorderColor
                visible: island.bw > 0.05
            }

            // --- palette sampler (24x24 offscreen canvas) ---
            Canvas {
                id: sampler
                width: 24; height: 24
                opacity: 0.01
                renderTarget: Canvas.Image
                property string loaded: ""

                function refresh() {
                    const u = win.thumbUrl
                    if (loaded !== "") unloadImage(loaded)
                    if (u === "") {
                        loaded = ""
                        win.palAccent = win.defAccent
                        win.palTint = win.defTint
                        return
                    }
                    loaded = u
                    loadImage(u)
                }
                onImageLoaded: requestPaint()
                onPaint: {
                    if (loaded === "" || !isImageLoaded(loaded)) return
                    var ctx = getContext("2d")
                    ctx.clearRect(0, 0, width, height)
                    ctx.drawImage(loaded, 0, 0, width, height)
                    var d = ctx.getImageData(0, 0, width, height).data
                    var r = 0, g = 0, b = 0, n = 0, best = null, bestScore = 0
                    for (var i = 0; i < d.length; i += 4) {
                        var R = d[i], G = d[i + 1], B = d[i + 2]
                        if (d[i + 3] < 128) continue
                        r += R; g += G; b += B; n++
                        var mx = Math.max(R, G, B), mn = Math.min(R, G, B)
                        var sat = mx === 0 ? 0 : (mx - mn) / mx
                        var lum = mx / 255
                        var score = lum > 0.2 ? sat * lum : 0
                        if (score > bestScore) { bestScore = score; best = [R, G, B] }
                    }
                    if (n === 0) return
                    if (best && bestScore > 0.12) {
                        var c = Qt.rgba(best[0] / 255, best[1] / 255, best[2] / 255, 1)
                        var h = c.hslHue < 0 ? 0 : c.hslHue
                        win.palAccent = Qt.hsla(h, Math.max(0.45, Math.min(c.hslSaturation, 0.9)), 0.78, 1)
                    } else {
                        win.palAccent = win.defAccent
                    }
                    win.palTint = Qt.rgba(r / n / 255 * 0.22, g / n / 255 * 0.22, b / n / 255 * 0.22, 1)
                }
            }
            Timer { id: refreshTimer; interval: 250; onTriggered: sampler.refresh() }

            // ================= COMPACT =================
            Item {
                id: compact
                width: win.compactW; height: win.compactH
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: parent.top
                opacity: island.expanded ? 0 : 1
                visible: opacity > 0.01
                Behavior on opacity { NumberAnimation { duration: 100 } }

                // ---- download mode: FDM logo, file name, percentage ----
                Item {
                    visible: win.mode === "dl"
                    anchors.fill: parent
                    Image {
                        x: 8
                        anchors.verticalCenter: parent.verticalCenter
                        width: win.compactH - 16; height: win.compactH - 16
                        source: win.dlIcon
                        sourceSize: Qt.size(96, 96)
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                    }
                    Column {
                        x: win.compactH + 2
                        anchors.verticalCenter: parent.verticalCenter
                        width: win.compactW - (win.compactH + 2) - 20
                        spacing: 4
                        Marquee {
                            width: parent.width
                            text: win.dlView?.name ?? ""
                            color: win.compactText; pixelSize: 15; bold: true
                        }
                        Item {
                            width: parent.width
                            height: 14
                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - 48
                                height: 5; radius: 2.5
                                color: "#40ffffff"
                                Rectangle {
                                    width: parent.width * win.dlRatio
                                    height: parent.height
                                    radius: parent.radius
                                    color: win.taskAccent
                                }
                            }
                            T {
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                text: win.pct(win.dlRatio)
                                color: win.taskAccent
                                font.pixelSize: 12; font.bold: true
                            }
                        }
                    }
                }

                // ---- other-window mode: another window of the same app (not the playing one) ----
                Item {
                    visible: win.mode === "window"
                    anchors.fill: parent
                    Image {
                        x: 8
                        anchors.verticalCenter: parent.verticalCenter
                        width: win.compactH - 16; height: win.compactH - 16
                        source: win.winIcon
                        sourceSize: Qt.size(96, 96)
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                    }
                    Column {
                        x: win.compactH + 2
                        anchors.verticalCenter: parent.verticalCenter
                        width: win.compactW - (win.compactH + 2) - 20
                        spacing: 2
                        Marquee {
                            width: parent.width
                            text: win.winTitle
                            color: win.compactText; pixelSize: 15; bold: true
                        }
                        T {
                            width: parent.width
                            text: win.winSite + "  ·  other window"
                            color: win.compactSubText; font.pixelSize: 12
                            elide: Text.ElideRight
                        }
                    }
                }

                // ---- media mode ----
                RoundArt {
                    visible: win.mode === "media"
                    x: 8
                    anchors.verticalCenter: parent.verticalCenter
                    width: win.compactH - 16; height: win.compactH - 16
                    radius: (win.compactH - 16) / 2
                    source: win.thumbUrl
                }
                Column {
                    visible: win.mode === "media"
                    x: win.compactH + 2
                    anchors.verticalCenter: parent.verticalCenter
                    width: win.compactW - (win.compactH + 2) - 20
                    spacing: 1
                    Marquee {
                        width: parent.width
                        text: win.titleOf(win.player)
                        color: win.compactText; pixelSize: 15; bold: true
                        paused: !(win.player?.isPlaying ?? false)
                    }
                    T {
                        width: parent.width
                        text: win.player?.trackArtist ?? ""
                        color: win.defAccent; font.pixelSize: 12
                        elide: Text.ElideRight
                    }
                }
            }

            // ================= EXPANDED =================
            Item {
                id: full
                width: win.baseFullW; height: win.baseFullH
                scale: win.expandScale
                transformOrigin: Item.Top
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: parent.top
                opacity: island.expanded ? 1 : 0
                visible: opacity > 0.01
                Behavior on opacity { NumberAnimation { duration: 140 } }

                CardDots {
                    count: win.cards.length
                    current: win.curIndex
                    accent: win.accentNow
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: win.baseFullH - 18
                    onPicked: i => win.selectIndex(i)
                }

                // ================= download mode =================
                DlRing {
                    visible: win.mode === "dl"
                    x: win.artX
                    anchors.verticalCenter: parent.verticalCenter
                    width: 168; height: 168
                    ratio: win.dlRatio
                    accent: win.taskAccent
                    icon: win.dlIcon
                    label: win.pct(win.dlRatio)
                }

                Row {
                    visible: win.mode === "dl"
                    x: win.cardX + (win.cardW - width) / 2
                    y: 16
                    spacing: 8
                    T {
                        anchors.verticalCenter: parent.verticalCenter
                        text: win.dlHeader
                        color: "#d0c8c8"; font.pixelSize: 13
                    }
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        height: 26; radius: 13
                        width: dlChipText.implicitWidth + 24
                        color: Qt.alpha(win.taskAccent, 0.25)
                        T {
                            id: dlChipText
                            anchors.centerIn: parent
                            text: win.dlApp
                            color: "white"; font.pixelSize: 13; font.bold: true
                        }
                    }
                }

                Rectangle {
                    visible: win.mode === "dl"
                    x: win.cardX; y: win.cardY
                    width: win.cardW; height: win.cardH
                    radius: win.cardR
                    color: win.cardColor

                    Marquee {
                        x: 14; y: 10
                        width: parent.width - 28
                        text: win.dlView?.name ?? ""
                        color: win.taskAccent; pixelSize: 20; bold: true
                        center: true
                    }
                    T {
                        x: 14; y: 42
                        width: parent.width - 28
                        text: win.fmtBytes(win.dlView?.done ?? 0, win.dlSI) + " of " + win.fmtBytes(win.dlView?.total ?? 0, win.dlSI)
                        color: "#e6dede"; font.pixelSize: 15
                        elide: Text.ElideRight
                        horizontalAlignment: Text.AlignHCenter
                    }
                    WaveBar {
                        x: 14; y: 74
                        width: parent.width - 28
                        ratio: win.dlRatio
                        accent: win.taskAccent
                        running: win.dlCardActive
                    }

                    // stat tiles
                    Rectangle {
                        x: 14; y: 108
                        width: (parent.width - 28 - 8) / 2; height: 74
                        radius: win.tileR
                        color: Qt.alpha(win.taskAccent, 0.14)
                        T {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 12
                            text: win.dlCardActive ? "Speed" : "Size"
                            color: "#b8b0b0"; font.pixelSize: 12
                        }
                        T {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 34
                            text: win.dlCardActive ? win.fmtSpeed(win.dlView?.speed ?? 0, win.dlSI) : win.fmtBytes(win.dlView?.total ?? 0, win.dlSI)
                            color: "white"; font.pixelSize: 20; font.bold: true
                        }
                    }
                    Rectangle {
                        x: 14 + (parent.width - 28 - 8) / 2 + 8; y: 108
                        width: (parent.width - 28 - 8) / 2; height: 74
                        radius: win.tileR
                        color: Qt.alpha(win.taskAccent, 0.14)
                        T {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 12
                            text: win.dlCardActive ? "Time left" : "Status"
                            color: "#b8b0b0"; font.pixelSize: 12
                        }
                        T {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 34
                            text: win.dlCardActive ? win.fmtEta(win.dlEta) : "Complete"
                            color: "white"; font.pixelSize: 20; font.bold: true
                        }
                    }
                }

                // ================= other-window mode =================
                Image {
                    visible: win.mode === "window"
                    x: win.artX + (168 - 128) / 2
                    anchors.verticalCenter: parent.verticalCenter
                    width: 128; height: 128
                    source: win.winIcon
                    sourceSize: Qt.size(256, 256)
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                }

                Row {
                    visible: win.mode === "window"
                    x: win.cardX + (win.cardW - width) / 2
                    y: 16
                    spacing: 8
                    T {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Other window of"
                        color: "#d0c8c8"; font.pixelSize: 13
                    }
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        height: 26; radius: 13
                        width: winChipText.implicitWidth + 24
                        color: Qt.alpha(win.defAccent, 0.25)
                        T {
                            id: winChipText
                            anchors.centerIn: parent
                            text: win.winSite
                            color: "white"; font.pixelSize: 13; font.bold: true
                        }
                    }
                }

                Rectangle {
                    visible: win.mode === "window"
                    x: win.cardX; y: win.cardY
                    width: win.cardW; height: win.cardH
                    radius: win.cardR
                    color: win.cardColor

                    Marquee {
                        x: 14; y: 14
                        width: parent.width - 28
                        text: win.winTitle
                        color: win.defAccent; pixelSize: 20; bold: true
                        center: true
                    }
                    T {
                        x: 14; y: 54
                        width: parent.width - 28
                        text: "Switching pauses what's playing\nand takes you to this window"
                        color: "#b8b0b0"; font.pixelSize: 13
                        horizontalAlignment: Text.AlignHCenter
                    }
                    Rectangle {
                        x: 14; y: 116
                        width: parent.width - 28; height: 58
                        radius: 29
                        color: Qt.alpha(win.defAccent, switchArea.containsMouse ? 0.4 : 0.28)
                        T {
                            anchors.centerIn: parent
                            text: "Switch to " + (win.winAppName !== "" ? win.winAppName : "this window")
                            color: "white"; font.pixelSize: 16; font.bold: true
                        }
                        MouseArea {
                            id: switchArea
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: win.switchToWindow(win.curWindow)
                        }
                    }
                }

                // ================= media mode =================
                CookieArt {
                    visible: win.mode === "media"
                    x: win.artX
                    anchors.verticalCenter: parent.verticalCenter
                    width: 168; height: 168
                    source: win.thumbUrl
                    lobes: win.cookieLobes
                    depth: win.cookieDepth
                    spinMs: win.cookieSpinMs
                    spinning: win.spinCookie && island.expanded && (win.player?.isPlaying ?? false)
                }

                // "Listening from [Brave]"
                Row {
                    visible: win.mode === "media"
                    x: win.cardX + (win.cardW - width) / 2
                    y: 16
                    spacing: 8
                    T {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Listening from"
                        color: "#d0c8c8"; font.pixelSize: 13
                    }
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        height: 26; radius: 13
                        width: chipText.implicitWidth + 24
                        color: Qt.alpha(win.palAccent, 0.25)
                        T {
                            id: chipText
                            anchors.centerIn: parent
                            text: win.player?.identity ?? ""
                            color: "white"; font.pixelSize: 13; font.bold: true
                        }
                    }
                }

                // card
                Rectangle {
                    id: card
                    visible: win.mode === "media"
                    x: win.cardX; y: win.cardY
                    width: win.cardW; height: win.cardH
                    radius: win.cardR
                    color: win.cardColor

                    Marquee {
                        x: 14; y: 10
                        width: parent.width - 28
                        text: win.titleOf(win.player)
                        color: win.palAccent; pixelSize: 22; bold: true
                        center: true
                    }
                    T {
                        x: 14; y: 44
                        width: parent.width - 28
                        text: win.player?.trackArtist ?? ""
                        color: "#e6dede"; font.pixelSize: 14
                        elide: Text.ElideRight
                        horizontalAlignment: Text.AlignHCenter
                    }

                    // wavy progress bar
                    Item {
                        id: bar
                        x: 14; y: 76
                        width: parent.width - 28; height: 18
                        readonly property real ratio:
                            (win.player && win.player.length > 0)
                                ? Math.min(1, win.player.position / win.player.length) : 0
                        readonly property real playedW: width * ratio
                        // wave height: full while playing, flattens to a straight line when paused (and waves again on play)
                        property real amp: (win.player?.isPlaying ?? false) ? win.waveAmp : 0
                        Behavior on amp { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }

                        // remaining part: straight line
                        Rectangle {
                            x: bar.playedW
                            width: bar.width - bar.playedW
                            height: 4; radius: 2
                            anchors.verticalCenter: parent.verticalCenter
                            color: "#40ffffff"
                        }

                        // played part: moving wave, clipped to the played width
                        Item {
                            width: bar.playedW
                            height: bar.height
                            clip: true
                            Shape {
                                id: wave
                                width: bar.width + win.waveLength
                                height: bar.height
                                layer.enabled: true
                                layer.samples: 4
                                ShapePath {
                                    strokeColor: win.palAccent
                                    strokeWidth: 4
                                    fillColor: "transparent"
                                    capStyle: ShapePath.RoundCap
                                    joinStyle: ShapePath.RoundJoin
                                    PathPolyline {
                                        path: win.wavePoints(bar.width + win.waveLength, bar.height,
                                                             win.waveLength, bar.amp)
                                    }
                                }
                                NumberAnimation on x {
                                    from: 0; to: -win.waveLength
                                    duration: win.wavePeriodMs
                                    loops: Animation.Infinite
                                    running: true
                                    paused: !(island.expanded && bar.amp > 0.01)
                                }
                            }
                        }

                        // handle
                        Rectangle {
                            width: 12; height: 12; radius: 6
                            anchors.verticalCenter: parent.verticalCenter
                            x: bar.playedW - 6
                            color: win.palAccent
                        }

                        MouseArea {
                            anchors.fill: parent
                            preventStealing: true
                            function seek(mx) {
                                if (win.player && win.player.canSeek && win.player.length > 0)
                                    win.player.position = Math.max(0, Math.min(1, mx / width)) * win.player.length
                            }
                            onPressed: mouse => seek(mouse.x)
                            onPositionChanged: mouse => { if (pressed) seek(mouse.x) }
                        }
                    }
                    T {
                        x: 14; y: 98
                        text: win.fmt(win.player?.position ?? 0)
                        color: "#c8c0c0"; font.pixelSize: 12
                    }
                    T {
                        x: parent.width - 14 - width; y: 98
                        text: win.fmt(win.player?.length ?? 0)
                        color: "#c8c0c0"; font.pixelSize: 12
                    }

                    // controls
                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 136
                        spacing: 8
                        IconButton {
                            path: win.pPrev; size: 18; bw: 72; bh: 46
                            fill: "#1affffff"
                            enabled: win.player?.canGoPrevious ?? false
                            onClicked: win.player?.previous()
                        }
                        IconButton {
                            path: win.player?.isPlaying ? win.pPause : win.pPlay
                            size: 22; bw: 150; bh: 46
                            fill: win.palAccent
                            tint: "#16161a"
                            enabled: win.player?.canTogglePlaying ?? false
                            onClicked: { win.islandPressAt = Date.now(); win.player?.togglePlaying() }
                        }
                        IconButton {
                            path: win.pNext; size: 18; bw: 72; bh: 46
                            fill: "#1affffff"
                            enabled: win.player?.canGoNext ?? false
                            onClicked: win.player?.next()
                        }
                    }
                }
            }
        }
    }
}
