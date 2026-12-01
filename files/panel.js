// Plasma desktop script: puts the Dictation, Enter, Esc and Slash buttons in the middle of the taskbar.
// The installer prepends `var MODE = "add";` or `var MODE = "remove";` and runs it through plasmashell.
// It prints "PANEL <id>" and "ORDER <applet ids>" so the installer can fix the widget order
// (Plasma only applies a new order after a restart of the panel).
var HOME = HOME || "";
var NAMES = ["dictation", "enter", "esc", "slash"];
var TAG = "dictation-spacer";

function isOurs(entry) {
  for (var i = 0; i < NAMES.length; i++)
    if (entry.indexOf("/applications/" + NAMES[i] + ".desktop") >= 0) return true;
  return false;
}

var done = false;
var ps = panels();
for (var p = 0; p < ps.length && !done; p++) {
  var panel = ps[p];
  var ws = panel.widgets();
  var tasks = null;
  for (var i = 0; i < ws.length; i++)
    if (ws[i].type == "org.kde.plasma.icontasks" || ws[i].type == "org.kde.plasma.taskmanager") { tasks = ws[i]; break; }
  if (!tasks) continue;
  done = true;

  tasks.currentConfigGroup = ["General"];
  var list = String(tasks.readConfig("launchers", "")).split(",").filter(function (e) { return e && !isOurs(e); });

  // Spacers added by an earlier run are recognised by a tag in their configuration.
  var ours = [];
  for (var j = 0; j < ws.length; j++) {
    if (ws[j].type != "org.kde.plasma.panelspacer") continue;
    ws[j].currentConfigGroup = ["Dictation"];
    if (String(ws[j].readConfig("tag", "")) == TAG) ours.push(ws[j]);
  }

  if (MODE == "remove") {
    tasks.writeConfig("launchers", list.join(","));
    tasks.writeConfig("fill", true);
    for (var k = 0; k < ours.length; k++) ours[k].remove();
    print("REMOVED\n");
    break;
  }

  NAMES.forEach(function (n) { list.push("file://" + HOME + "/.local/share/applications/" + n + ".desktop"); });
  tasks.writeConfig("launchers", list.join(","));
  tasks.writeConfig("fill", false);           // the task manager stops stretching, so it can sit in the middle

  while (ours.length < 2) {
    var s = panel.addWidget("org.kde.plasma.panelspacer");
    s.currentConfigGroup = ["Dictation"];
    s.writeConfig("tag", TAG);
    ours.push(s);
  }

  // Wanted order: everything as before, with one spacer right before and one right after the task manager.
  var order = [];
  panel.widgets().forEach(function (w) {
    if (w.id != ours[0].id && w.id != ours[1].id) order.push(w.id);
  });
  var at = order.indexOf(tasks.id);
  order.splice(at, 0, ours[0].id);
  order.splice(at + 2, 0, ours[1].id);
  print("PANEL " + panel.id + "\nORDER " + order.join(";") + "\n");
}
if (!done) print("NOPANEL\n");
