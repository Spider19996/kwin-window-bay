.pragma library
// Places of n tiles that fill the given space as well as possible.
// Returns { width, height, places: [{ x, y, width, height }] }.
//   grid          rows filled from the left
//   triangleDown  rows centered, the wide ones on top: 3 become 2 + 1
//   triangleUp    rows centered, the wide ones at the bottom
//   feature       the first tile large, the others small beside it
//   row, column   a single line, or more of them before the tiles get too small

function filled(n, columns) {
    const rows = [];
    for (let left = n; left > 0; left -= columns) rows.push(Math.min(columns, left));
    return rows;
}

function rowsFor(kind, n, lines) {
    if (kind === "row") return filled(n, Math.ceil(n / lines));
    if (kind === "column") return filled(n, lines);
    if (kind === "triangleDown" || kind === "triangleUp") {
        const lines = Math.ceil(n / Math.ceil(Math.sqrt(n)));
        const rows = [];
        for (let i = 0; i < lines; i++) rows.push(Math.floor(n / lines) + (i < n % lines ? 1 : 0));
        return kind === "triangleUp" ? rows.reverse() : rows;
    }
    return filled(n, n <= 3 ? n : Math.ceil(Math.sqrt(n)));
}

function feature(n, space) {
    const gap = space.gap, header = space.header;
    const columns = n - 1 <= 3 ? 1 : n - 1 <= 8 ? 2 : 3;
    const lines = Math.max(2, Math.ceil((n - 1) / columns));
    const tall = w => w * 9 / 16 + header;
    const small = w => ((tall(w) - (lines - 1) * gap) / lines - header) * 16 / 9;
    // Everything grows evenly with the large tile, so two points give the line.
    const total = w => w + columns * (small(w) + gap);
    const slope = total(1) - total(0);
    const w = Math.floor(Math.min(space.largest * 1.6, (space.height - header) * 16 / 9, (space.width - total(0)) / slope));
    const h = Math.floor(tall(w)), sw = Math.floor(small(w)), sh = Math.floor((h - (lines - 1) * gap) / lines);
    if (sw < 140) return null;      // too small to be useful
    const places = [{ x: 0, y: 0, width: w, height: h }];
    for (let i = 0; i < n - 1; i++)
        places.push({ x: w + gap + (i % columns) * (sw + gap), y: Math.floor(i / columns) * (sh + gap), width: sw, height: sh });
    return { width: w + columns * (sw + gap), height: h, places: places };
}

function arrange(kind, count, space) {
    const n = Math.max(1, count), gap = space.gap;
    if (kind === "feature" && n > 1) {
        const found = feature(n, space);
        if (found) return found;
        kind = "triangleDown";
    }
    let rows, columns, w;
    for (let lines = 1; lines <= n; lines++) {
        rows = rowsFor(kind, n, lines);
        columns = Math.max(...rows);
        w = Math.max(120, Math.floor(Math.min(space.largest, (space.width - (columns - 1) * gap) / columns,
            ((space.height - (rows.length - 1) * gap) / rows.length - space.header) * 16 / 9)));
        if (w >= 200 || (kind !== "row" && kind !== "column")) break;
    }
    const h = Math.floor(w * 9 / 16) + space.header;
    const width = columns * w + (columns - 1) * gap, places = [];
    rows.forEach((length, row) => {
        const start = kind === "grid" ? 0 : Math.round((width - length * w - (length - 1) * gap) / 2);
        for (let i = 0; i < length; i++) places.push({ x: start + i * (w + gap), y: row * (h + gap), width: w, height: h });
    });
    return { width: width, height: rows.length * h + (rows.length - 1) * gap, places: places };
}

// Geometry of the main monitor: the one chosen in the settings, or the largest other one.
function mainScreen(screens, here, chosen) {
    const others = Array.from(screens).filter(s => s.virtualX !== here.x || s.virtualY !== here.y);
    const s = others.find(s => s.name === chosen) || others.sort((a, b) => b.width * b.height - a.width * a.height)[0];
    return s ? Qt.rect(s.virtualX, s.virtualY, s.width, s.height) : here;
}

// On which side of this monitor another one is: "up", "down", "left" or "right".
function side(here, other) {
    const away = {
        up: here.y - other.y - other.height, down: other.y - here.y - here.height,
        left: here.x - other.x - other.width, right: other.x - here.x - here.width };
    return Object.keys(away).reduce((best, name) => away[name] > away[best] ? name : best, "up");
}
