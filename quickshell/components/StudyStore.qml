pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Pomodoro timer and daily study/work log. A singleton, so it keeps counting
// when the control centre is closed. Saved in ~/.local/state/athena/study.json.
Singleton {
    id: store

    readonly property string statePath: Theme.stateDir + "/study.json"

    // settings (saved)
    property int focusMinutes: 25
    property int shortBreakMinutes: 5
    property int longBreakMinutes: 15
    property int dailyGoalMinutes: 240      // 4h default
    property string category: "study"       // "study" | "work"

    // history (saved): { "YYYY-MM-DD": { "study": sec, "work": sec } }
    property var days: ({})
    property int totalSessions: 0
    property int bestStreak: 0
    property int dataVersion: 0             // bumped on mutation so QML bindings refresh

    // timer state
    property string phase: "focus"          // "focus" | "short" | "long"
    property bool running: false
    property int secondsLeft: 25 * 60
    property int sessionCount: 0            // focus sessions completed in current cycle
    property int unsavedFocusSec: 0         // flushed periodically and on stop/pause
    property bool loaded: false

    // Tracks current date string so midnight rollover updates "today" cleanly.
    property string todayKey: formatDateKey(new Date())

    function pad2(n) {
        return (n < 10 ? "0" : "") + n;
    }

    function formatDateKey(d) {
        return d.getFullYear() + "-" + pad2(d.getMonth() + 1) + "-" + pad2(d.getDate());
    }

    function offsetDateKey(daysAgo) {
        const d = new Date();
        d.setHours(12, 0, 0, 0);
        d.setDate(d.getDate() - daysAgo);
        return formatDateKey(d);
    }

    function shortDayLabel(daysAgo) {
        if (daysAgo === 0) return "today";
        const d = new Date();
        d.setHours(12, 0, 0, 0);
        d.setDate(d.getDate() - daysAgo);
        const names = ["sun", "mon", "tue", "wed", "thu", "fri", "sat"];
        return names[d.getDay()];
    }

    function formatClock(sec) {
        const s = Math.max(0, Math.floor(sec));
        const m = Math.floor(s / 60);
        const r = s % 60;
        return pad2(m) + ":" + pad2(r);
    }

    function formatDuration(sec) {
        const s = Math.max(0, Math.floor(sec));
        const h = Math.floor(s / 3600);
        const m = Math.floor((s % 3600) / 60);
        if (h > 0)
            return h + "h " + (m < 10 ? "0" : "") + m + "m";
        if (m > 0)
            return m + "m";
        return s > 0 ? s + "s" : "0m";
    }

    function formatHoursShort(sec) {
        const h = Math.max(0, sec) / 3600;
        return (h >= 100 ? Math.round(h) : h.toFixed(1)) + "h";
    }

    function phaseDuration(p) {
        if (p === "short") return store.shortBreakMinutes * 60;
        if (p === "long") return store.longBreakMinutes * 60;
        return store.focusMinutes * 60;
    }

    function dayEntry(key) {
        const _v = store.dataVersion;
        const e = store.days[key];
        if (!e) return { study: 0, work: 0 };
        return {
            study: Math.max(0, Math.floor(Number(e.study) || 0)),
            work: Math.max(0, Math.floor(Number(e.work) || 0))
        };
    }

    // derived stats
    readonly property int todayStudySec: {
        const _v = store.dataVersion;
        return store.dayEntry(store.todayKey).study;
    }
    readonly property int todayWorkSec: {
        const _v = store.dataVersion;
        return store.dayEntry(store.todayKey).work;
    }
    readonly property int todayTotalSec: todayStudySec + todayWorkSec
    readonly property int dailyGoalSec: Math.max(1800, store.dailyGoalMinutes * 60)
    readonly property real todayProgress: Math.min(1, todayTotalSec / dailyGoalSec)
    readonly property bool goalMetToday: todayTotalSec >= dailyGoalSec

    readonly property int allTimeSec: {
        const _v = store.dataVersion;
        let sum = 0;
        const ks = Object.keys(store.days);
        for (let i = 0; i < ks.length; ++i) {
            const e = store.days[ks[i]];
            if (e)
                sum += (Number(e.study) || 0) + (Number(e.work) || 0);
        }
        return Math.floor(sum);
    }

    readonly property int weekTotalSec: {
        const _v = store.dataVersion;
        let sum = 0;
        for (let i = 0; i < 7; ++i) {
            const e = store.dayEntry(store.offsetDateKey(i));
            sum += e.study + e.work;
        }
        return sum;
    }

    readonly property int currentStreak: {
        const _v = store.dataVersion;
        const goal = store.dailyGoalSec;
        let streak = 0;

        // Today counts if goal is already met; otherwise check starting from yesterday
        // so the streak doesn't appear broken every morning before the first session.
        const today = store.dayEntry(store.todayKey);
        let startOffset = (today.study + today.work >= goal) ? 0 : 1;

        for (let i = startOffset; i < 3650; ++i) {
            const e = store.dayEntry(store.offsetDateKey(i));
            if (e.study + e.work >= goal)
                streak++;
            else
                break;
        }
        return streak;
    }

    readonly property var last7Days: {
        const _v = store.dataVersion;
        const out = [];
        let maxVal = store.dailyGoalSec;
        for (let i = 6; i >= 0; --i) {
            const k = store.offsetDateKey(i);
            const e = store.dayEntry(k);
            const total = e.study + e.work;
            if (total > maxVal) maxVal = total;
            out.push({
                key: k,
                label: store.shortDayLabel(i),
                study: e.study,
                work: e.work,
                total: total,
                met: total >= store.dailyGoalSec,
                isToday: i === 0
            });
        }
        for (let i = 0; i < out.length; ++i) {
            out[i].scale = maxVal > 0 ? out[i].total / maxVal : 0;
            out[i].studyFrac = maxVal > 0 ? out[i].study / maxVal : 0;
            out[i].workFrac = maxVal > 0 ? out[i].work / maxVal : 0;
            out[i].goalFrac = maxVal > 0 ? store.dailyGoalSec / maxVal : 1;
        }
        return out;
    }

    readonly property color accentColor: store.phase === "focus"
        ? (store.category === "work" ? Theme.aegean : Theme.gold)
        : Theme.olive

    readonly property bool isActiveOrPaused: store.running || store.secondsLeft !== store.phaseDuration(store.phase)

    // persistence
    function loadFromJson(raw) {
        if (!raw || !raw.trim()) {
            store.loaded = true;
            return;
        }
        try {
            const doc = JSON.parse(raw);
            if (!doc || typeof doc !== "object") {
                store.loaded = true;
                return;
            }
            if (typeof doc.focusMinutes === "number" && doc.focusMinutes >= 1)
                store.focusMinutes = Math.min(180, Math.round(doc.focusMinutes));
            if (typeof doc.shortBreakMinutes === "number" && doc.shortBreakMinutes >= 1)
                store.shortBreakMinutes = Math.min(60, Math.round(doc.shortBreakMinutes));
            if (typeof doc.longBreakMinutes === "number" && doc.longBreakMinutes >= 1)
                store.longBreakMinutes = Math.min(90, Math.round(doc.longBreakMinutes));
            if (typeof doc.dailyGoalMinutes === "number" && doc.dailyGoalMinutes >= 30)
                store.dailyGoalMinutes = Math.min(720, Math.round(doc.dailyGoalMinutes));
            if (doc.category === "study" || doc.category === "work")
                store.category = doc.category;
            if (typeof doc.totalSessions === "number")
                store.totalSessions = Math.max(0, Math.round(doc.totalSessions));
            if (typeof doc.bestStreak === "number")
                store.bestStreak = Math.max(0, Math.round(doc.bestStreak));
            if (doc.days && typeof doc.days === "object" && !Array.isArray(doc.days))
                store.days = doc.days;

            if (!store.running && store.secondsLeft === 25 * 60 && store.phase === "focus")
                store.secondsLeft = store.focusMinutes * 60;

            store.dataVersion++;
            store.loaded = true;
        } catch (e) {
            console.warn("athena: study.json parse failed:", e);
            // the next save would overwrite it, so keep the unreadable history
            Quickshell.execDetached(["cp", store.statePath, store.statePath + ".corrupt"]);
            store.loaded = true;
        }
    }

    property bool savePending: false

    function save() {
        if (!store.loaded) return;
        const streakNow = store.currentStreak;
        if (streakNow > store.bestStreak)
            store.bestStreak = streakNow;

        const payload = JSON.stringify({
            focusMinutes: store.focusMinutes,
            shortBreakMinutes: store.shortBreakMinutes,
            longBreakMinutes: store.longBreakMinutes,
            dailyGoalMinutes: store.dailyGoalMinutes,
            category: store.category,
            totalSessions: store.totalSessions,
            bestStreak: store.bestStreak,
            days: store.days
        }, null, 2);

        if (saver.running) {
            store.savePending = true;
            return;
        }
        saver.command = [
            "sh", "-c",
            "mkdir -p \"$1\" && printf '%s\\n' \"$3\" > \"$2.tmp\" && mv \"$2.tmp\" \"$2\"",
            "--", Theme.stateDir, store.statePath, payload
        ];
        saver.running = true;
    }

    Process {
        id: saver
        onExited: {
            if (store.savePending) {
                store.savePending = false;
                store.save();
            }
        }
    }

    FileView {
        id: studyFile
        path: store.statePath
        preload: true
        blockLoading: true
        onLoaded: store.loadFromJson(text())
        onLoadFailed: store.loaded = true
    }

    // mutations
    function addLoggedSeconds(sec, cat) {
        if (sec <= 0) return;
        const key = store.formatDateKey(new Date());
        store.todayKey = key;

        const copy = Object.assign({}, store.days);
        const cur = copy[key] ? Object.assign({}, copy[key]) : { study: 0, work: 0 };
        const field = (cat === "work") ? "work" : "study";
        cur[field] = Math.max(0, Math.floor(Number(cur[field]) || 0)) + Math.floor(sec);
        copy[key] = cur;
        store.days = copy;
        store.dataVersion++;
    }

    function notify(title, body) {
        Quickshell.execDetached(["notify-send", "-a", "Athena", "-u", "normal", title, body]);
    }

    function toggle() {
        if (store.running) {
            store.running = false;
            store.save();
        } else {
            if (store.secondsLeft <= 0)
                store.secondsLeft = store.phaseDuration(store.phase);
            store.running = true;
        }
    }

    function reset() {
        store.running = false;
        store.unsavedFocusSec = 0;
        store.secondsLeft = store.phaseDuration(store.phase);
        store.save();
    }

    function setPhase(p) {
        store.running = false;
        store.phase = p;
        store.unsavedFocusSec = 0;
        store.secondsLeft = store.phaseDuration(p);
        store.save();
    }

    function setPreset(focusMin, shortMin, longMin) {
        store.focusMinutes = focusMin;
        store.shortBreakMinutes = shortMin;
        store.longBreakMinutes = longMin;
        if (!store.running)
            store.secondsLeft = store.phaseDuration(store.phase);
        store.save();
    }

    function setCategory(cat) {
        store.category = (cat === "work") ? "work" : "study";
        store.save();
    }

    function adjustGoal(deltaMin) {
        const next = Math.max(30, Math.min(720, store.dailyGoalMinutes + deltaMin));
        if (next === store.dailyGoalMinutes) return;
        store.dailyGoalMinutes = next;
        store.dataVersion++;
        store.save();
    }

    // finished = the countdown ran out; a skipped session is not a completed one
    function completePhase(finished) {
        store.running = false;
        store.unsavedFocusSec = 0;

        if (store.phase === "focus") {
            if (finished) {
                store.sessionCount++;
                store.totalSessions++;
            }
            const nextPhase = (finished && store.sessionCount % 4 === 0) ? "long" : "short";
            store.phase = nextPhase;
            store.secondsLeft = store.phaseDuration(nextPhase);
            store.save();
            if (finished) {
                store.notify(
                    "Focus complete",
                    "Today: " + store.formatDuration(store.todayTotalSec)
                        + " · streak " + store.currentStreak + "d"
                        + (nextPhase === "long" ? " · long break" : " · short break")
                );
            }
        } else {
            store.phase = "focus";
            store.secondsLeft = store.phaseDuration("focus");
            store.save();
            if (finished)
                store.notify("Break over", "Ready for the next " + store.focusMinutes + "m session.");
        }
    }

    function skipPhase() {
        store.completePhase(false);
    }

    // countdown ticker
    Timer {
        id: ticker
        interval: 1000
        repeat: true
        running: store.running
        onTriggered: {
            if (store.phase === "focus") {
                const prevGoalMet = store.goalMetToday;
                store.addLoggedSeconds(1, store.category);
                store.unsavedFocusSec++;

                if (!prevGoalMet && store.goalMetToday) {
                    store.notify(
                        "Daily goal reached",
                        store.formatDuration(store.todayTotalSec)
                            + " logged today · streak " + store.currentStreak + "d"
                    );
                }

                if (store.unsavedFocusSec >= 30) {
                    store.unsavedFocusSec = 0;
                    store.save();
                }
            }

            if (store.secondsLeft > 1) {
                store.secondsLeft--;
            } else {
                store.secondsLeft = 0;
                store.completePhase(true);
            }
        }
    }

    // Keep todayKey fresh if the session runs past midnight.
    Timer {
        interval: 60000
        repeat: true
        running: true
        onTriggered: {
            const k = store.formatDateKey(new Date());
            if (k !== store.todayKey) {
                store.todayKey = k;
                store.dataVersion++;
            }
        }
    }
}
