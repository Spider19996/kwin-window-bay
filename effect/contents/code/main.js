/*
 * Window Bay - KWin effect
 *
 * Parking a window means moving it to another monitor and minimizing it. Other
 * effects would animate these steps one after the other. This effect shows a
 * single flight from where the window was to its tile, and back.
 *
 * The KWin script announces a change by setting the opacity to a marker value
 * for a moment. The effect then becomes the active full screen effect, which
 * makes the other animations stand aside. Without an announcement it does
 * nothing, so ordinary minimizing looks as usual.
 */
"use strict";

const MARK_PARK = 0.9871;   // stay in place until the window is minimized, then fly
const MARK_GO = 0.9873;     // stay in place until the window is visible again, then fly to it
const MARK_RESTORE = 0.9875; // any window: a parked window is about to be restored
const FADE = 140;           // the window fades out over the live preview

const shelf = {
    duration: 280,

    loadConfig: function () {
        // Follow the system setting only for "no animations at all".
        shelf.duration = animationTime(1000) > 1 ? Math.max(1, Number(effect.readConfig("Duration", 280))) : 1;
    },

    copy: function (r) { return { x: r.x, y: r.y, width: r.width, height: r.height }; },

    // Size and centre in screen coordinates. They do not depend on where the
    // window really is, so it can move underneath a running animation.
    run: function (w, from, to, duration, extra) {
        const size = r => ({ value1: r.width, value2: r.height });
        const centre = r => ({ value1: r.x + r.width / 2, value2: r.y + r.height / 2 });
        return animate({
            window: w, duration: duration, curve: QEasingCurve.InOutCubic, fullScreen: true,
            animations: [
                { type: Effect.Size, from: size(from), to: size(to) },
                { type: Effect.Position, from: centre(from), to: centre(to) }
            ].concat(extra || [])
        });
    },

    // Replaces the running animation without a gap.
    play: function (w, stage, ids) {
        const old = w.shelfIds;
        w.shelfIds = ids;
        w.shelfStage = stage;
        if (old) cancel(old);
    },

    // The live preview keeps the window's proportions, so the flight has to end
    // on the fitted picture inside the published tile.
    tile: function (w, shape) {
        let area = shelf.copy(w.iconGeometry);
        if (area.width < 40 || area.height < 40) {      // no layout, or only a taskbar entry
            const g = w.geometry;
            area = { x: g.x + g.width / 2 - 240, y: g.y + g.height / 2 - 135, width: 480, height: 270 };
        }
        const f = Math.min(area.width / shape.width, area.height / shape.height);
        const width = shape.width * f, height = shape.height * f;
        return { x: area.x + (area.width - width) / 2, y: area.y + (area.height - height) / 2, width: width, height: height };
    },

    // Geometry Change Mod wobbles the windows into their tiles itself.
    delegated: function () {
        const other = "kwin4_effect_geometry_change_mod";
        return effects.isEffectLoaded(other) && /shelfFlight/.test(effects.supportInformation(other));
    },

    announced: function (w, value) {
        const is = mark => Math.abs(value - mark) < 0.00005;
        const park = is(MARK_PARK);
        if (!park && !is(MARK_GO) && !is(MARK_RESTORE)) return;
        if (shelf.delegated()) return;
        if (effects.hasActiveFullScreenEffect && !effect.isActiveFullScreenEffect) return;
        if (is(MARK_RESTORE)) {     // an invisible animation keeps the others away until then
            const host = effects.stackingOrder.find(o => !o.minimized);
            if (host) animate({ window: host, duration: 400, fullScreen: true, type: Effect.Opacity, from: 1, to: 1 });
            return;
        }
        if (w.minimized && park) return;
        const here = w.minimized ? shelf.tile(w, w.geometry) : shelf.copy(w.geometry);
        w.shelfFrom = here;
        shelf.play(w, park ? "hold" : "carry", shelf.run(w, here, here, 700));
    },

    minimized: function (w) {
        if (!effect.isActiveFullScreenEffect) return;
        if (w.minimized && w.shelfStage !== "hold") return;     // only what was announced
        if (w.minimized) {
            const from = w.shelfFrom || shelf.copy(w.geometry);
            w.shelfTo = shelf.tile(w, w.geometry);
            w.shelfFrom = null;
            w.shelfStart = Date.now();
            shelf.play(w, "in", shelf.run(w, from, w.shelfTo, shelf.duration));
        } else {
            const from = w.shelfStage === "carry" ? w.shelfFrom : shelf.tile(w, w.geometry);
            w.shelfStart = Date.now();
            shelf.play(w, "out", shelf.run(w, from, shelf.copy(w.geometry), shelf.duration));
        }
    },

    // Maximizing and tiling may arrive while the window is already on its way.
    moved: function (w) {
        if ((w.shelfStage !== "out" && w.shelfStage !== "in") || !w.shelfIds) return;
        // The tile is only known for a moment. Then it stays the one the flight began with.
        const known = w.iconGeometry.width >= 40 && w.iconGeometry.height >= 40;
        if (w.shelfStage === "in" && !known) return;
        const g = w.shelfStage === "in" ? shelf.tile(w, w.geometry) : w.geometry;
        if (w.shelfStage === "in") w.shelfTo = g;
        const left = Math.max(shelf.duration * 0.5, shelf.duration - (Date.now() - w.shelfStart));
        retarget(w.shelfIds[0], { value1: g.width, value2: g.height }, left);
        retarget(w.shelfIds[1], { value1: g.x + g.width / 2, value2: g.y + g.height / 2 }, left);
    },

    ended: function (w, id) {
        if (!w || !w.shelfIds || w.shelfIds.indexOf(id) !== w.shelfIds.length - 1) return;
        const stage = w.shelfStage;
        w.shelfIds = null;
        w.shelfStage = "";
        w.shelfFrom = null;
        if (stage === "in" && w.minimized) {
            shelf.play(w, "fade", shelf.run(w, w.shelfTo, w.shelfTo, FADE, [{ type: Effect.Opacity, from: 1, to: 0 }]));
        }
    },

    watch: function (w) {
        w.windowOpacityChanged.connect((win, before, now) => shelf.announced(w, now));
        w.minimizedChanged.connect(() => shelf.minimized(w));
        w.windowFrameGeometryChanged.connect(() => shelf.moved(w));
    }
};

shelf.loadConfig();
effect.configChanged.connect(shelf.loadConfig);
effect.animationEnded.connect(shelf.ended);
effects.windowAdded.connect(shelf.watch);
effects.stackingOrder.forEach(shelf.watch);
