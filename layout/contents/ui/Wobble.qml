// Lets an item wobble to its new place like a window does with Wobbly Windows.
// The item itself is there at once. Only its picture stays behind, on 4x4 points
// that are pulled along by springs. Shader: ../shaders, compiled with
//   qsb --glsl "100 es,120,150" -b -o wobble.vert.qsb wobble.vert    (.frag without -b)
import QtQuick

QtObject {
    id: wobble

    property bool enabled: true
    property real x             // place and size of the item on the screen
    property real y
    property real width
    property real height
    property var grab: null     // point held by the pointer, from 0 to 1 in both directions
    readonly property bool active: clock.running
    property matrix4x4 dx
    property matrix4x4 dy

    // Springs, per second squared, and friction, per second.
    readonly property real pull: 260
    readonly property real coupling: 160
    readonly property real friction: 15

    property var last: ({ x: 0, y: 0, width: 0, height: 0 })
    property var px: new Array(16).fill(0)      // offset of point 4 * column + row
    property var py: new Array(16).fill(0)
    property var vx: new Array(16).fill(0)
    property var vy: new Array(16).fill(0)
    property var weight: new Array(16).fill(1)

    onXChanged: moved()
    onYChanged: moved()
    onWidthChanged: moved()
    onHeightChanged: moved()
    onEnabledChanged: moved()

    function moved() {
        const old = last;
        last = { x: x, y: y, width: width, height: height };
        if (!enabled) { stop(); return; }
        let mx = 0, my = 0;
        for (let i = 0; i < 16; ++i) {
            const u = Math.floor(i / 4) / 3, v = (i % 4) / 3;
            px[i] += old.x - x + u * (old.width - width);
            py[i] += old.y - y + v * (old.height - height);
            mx -= px[i] / 16;
            my -= py[i] / 16;
        }
        // The side in front is pulled hardest, the rest trails behind.
        const way = Math.hypot(mx, my);
        for (let i = 0; i < 16; ++i) {
            const u = Math.floor(i / 4) / 3 - 0.5, v = (i % 4) / 3 - 0.5;
            const ahead = way > 1 ? (u * mx + v * my) / way : 0;
            const aside = way > 1 ? (u * my - v * mx) / way : 0;
            weight[i] = Math.max(0.3, 0.75 + 0.6 * ahead - 0.5 * aside * aside);
            // Held by the pointer, the place around it follows almost at once.
            if (grab) weight[i] = 0.6 + 12 * Math.exp(-8 * (Math.pow(u + 0.5 - grab.x, 2) + Math.pow(v + 0.5 - grab.y, 2)));
        }
        show();
        clock.running = true;
    }
    function stop() {
        clock.running = false;
        for (const list of [px, py, vx, vy]) list.fill(0);
    }
    function show() {
        dx = Qt.matrix4x4(...px);
        dy = Qt.matrix4x4(...py);
    }
    function step(p, v, t) {
        const force = p.map((here, i) => {
            const c = Math.floor(i / 4), r = i % 4;
            let f = -pull * weight[i] * here - friction * v[i];
            if (c > 0) f += coupling * (p[i - 4] - here);
            if (c < 3) f += coupling * (p[i + 4] - here);
            if (r > 0) f += coupling * (p[i - 1] - here);
            if (r < 3) f += coupling * (p[i + 1] - here);
            return f;
        });
        for (let i = 0; i < 16; ++i) { v[i] += force[i] * t; p[i] += v[i] * t; }
    }

    readonly property FrameAnimation clock: FrameAnimation {
        onTriggered: {
            for (let left = Math.min(frameTime, 0.05); left > 0; left -= 0.005) {
                const t = Math.min(left, 0.005);
                wobble.step(wobble.px, wobble.vx, t);
                wobble.step(wobble.py, wobble.vy, t);
            }
            const most = list => Math.max(...list.map(Math.abs));
            if (most(wobble.px) < 0.3 && most(wobble.py) < 0.3 && most(wobble.vx) < 4 && most(wobble.vy) < 4) wobble.stop();
            else wobble.show();
        }
    }

    readonly property Component effect: Component {
        ShaderEffect {
            property matrix4x4 dx: wobble.dx
            property matrix4x4 dy: wobble.dy
            property size size: Qt.size(width, height)
            mesh: GridMesh { resolution: Qt.size(16, 12) }
            vertexShader: "../shaders/wobble.vert.qsb"
            fragmentShader: "../shaders/wobble.frag.qsb"
        }
    }
}
