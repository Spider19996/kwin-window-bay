.pragma library
// Which programs never open a second window. Desktop files can say so, but few do.
const known = /discord|vesktop|vencord|steam$|spotify|signal|telegram|whatsapp|slack|teams|element|zoom|metrolist|youtube.?music|heroic|lutris|bottles|obs|keepass|bitwarden|1password|elisa|strawberry|todoist|obsidian|systemsettings|plasma-systemmonitor|discover/i;

// the same program with and without the ending of its desktop file
function id(app) { return String(app).replace(/\.desktop$/, ""); }

// changes: list of "+program" and "-program" made in the settings
function single(app, launcher, canLaunch, changes) {
    app = id(app);
    changes = changes.map(id);
    if (changes.includes("+" + app)) return true;
    if (changes.includes("-" + app)) return false;
    return known.test(app) || (!!launcher && canLaunch === false);
}
