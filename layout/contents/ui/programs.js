.pragma library
// Which programs never open a second window. Desktop files can say so, but few do.
const known = /discord|vesktop|vencord|steam(\.desktop)?$|spotify|signal|telegram|whatsapp|slack|teams|element|zoom|metrolist|youtube.?music|heroic|lutris|bottles|obs|keepass|bitwarden|1password|elisa|strawberry|todoist|obsidian|systemsettings|plasma-systemmonitor|discover/i;

// changes: list of "+program" and "-program" made in the settings
function single(app, launcher, canLaunch, changes) {
    if (changes.includes("+" + app)) return true;
    if (changes.includes("-" + app)) return false;
    return known.test(app) || (String(launcher) !== "" && canLaunch === false);
}
