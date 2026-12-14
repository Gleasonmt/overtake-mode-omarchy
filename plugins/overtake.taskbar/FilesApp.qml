import QtQuick
import Quickshell

// Omarchy's file manager, as a pin or a desktop icon: Files (folio) from Omarchy
// 4.6, Nautilus before it. "files" in a list stands for it. So does Nautilus'
// own id where Nautilus isn't installed: Overtake's lists named it until 0.1.23,
// and a list you already have is never rewritten.
QtObject {
  readonly property string nautilus: "org.gnome.Nautilus"
  readonly property bool hasFolio: DesktopEntries.applications.values.length >= 0 && !!DesktopEntries.byId("folio")
  readonly property bool hasNautilus: DesktopEntries.applications.values.length >= 0 && !!DesktopEntries.byId(nautilus)
  readonly property string appId: hasFolio || !hasNautilus ? "folio" : nautilus

  function resolve(id) {
    id = String(id)
    return id === "files" || (id === nautilus && !hasNautilus) ? appId : id
  }
  // A list of pins as the apps they stand for, each once.
  function resolveAll(ids) {
    return (ids || []).map(resolve).filter(function(id, i, all) { return all.indexOf(id) === i })
  }
}
