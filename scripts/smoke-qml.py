#!/usr/bin/env python3
"""Load the plugin's real QML against an installed Omarchy shell.

Requires Quickshell and a Wayland session. The panel stays hidden. The fixture
uses disposable HOME/state and offline backend/demo data, so it neither fetches live data
nor changes the desktop. Backend behavior is tested separately.
"""
import argparse
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

PROJECT = Path(__file__).resolve().parents[1]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=Path, help='New directory for the fixture and runtime.log')
    args = parser.parse_args()
    shell = Path(os.environ.get('OMARCHY_PATH', '/usr/share/omarchy')) / 'shell'
    if not (shell / 'Ui/qmldir').is_file() or not shutil.which('quickshell'):
        parser.error('Installed Omarchy shell modules and Quickshell are required')
    output = args.output.resolve() if args.output else Path(tempfile.mkdtemp(prefix='plugin-qml-smoke-'))
    if output == PROJECT or PROJECT in output.parents:
        parser.error('The fixture output must be outside the source tree')
    if args.output:
        output.mkdir(parents=True, exist_ok=False)
    for module in ('Commons', 'Ui'):
        (output / module).symlink_to(shell / module, target_is_directory=True)
    plugin = output / 'plugin'
    shutil.copytree(PROJECT, plugin, ignore=shutil.ignore_patterns('.git', '__pycache__', '.venv', 'docs', 'tests'))
    # Demo mode has no live network requests or notifications.
    home = output / 'home'
    home.mkdir()
    language = home / 'language'
    language.write_text('en\n')
    (output / 'shell.qml').write_text('''import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons as Commons
import qs.Ui as Ui
import "plugin" as Plugin
ShellRoot {
  id: test
  property bool permitsService: false
  property int ticks: 0
  property string firstTimestamp: ""
  property var languageFile: FileView {
    path: Quickshell.env("OMARCHY_LANGUAGE_FILE")
  }
  function require(condition, label) {
    if (!condition) {
      console.error("PLUGIN_QML_FAIL " + label)
      Qt.quit()
    }
  }
  property var service: Plugin.Service { Component.onCompleted: configure({demo: true}) }
  property QtObject shellFacade: QtObject {
    function serviceFor(id) { return id === "neil.acid-alerts" ? test.service : null }
  }
  property QtObject replacementFacade: QtObject {
    function serviceFor(id) { return test.permitsService && id === "neil.acid-alerts" ? test.service : null }
  }
  property QtObject stockBar: Ui.PluginBarApi {
    pluginId: "neil.acid-alerts"
    moduleName: "neil.acid-alerts"
    foreground: Commons.Color.foreground
    barForeground: Commons.Color.foreground
    urgent: Commons.Color.urgent
    fontFamily: Commons.Style.font.family
    barSize: 32
    shell: test.shellFacade
  }
  property QtObject replacementBar: Ui.PluginBarApi {
    pluginId: "neil.acid-alerts"
    moduleName: "neil.acid-alerts"
    foreground: Commons.Color.foreground
    barForeground: Commons.Color.foreground
    urgent: Commons.Color.urgent
    fontFamily: Commons.Style.font.family
    barSize: 32
    shell: test.replacementFacade
  }
  property var widget: Plugin.BarWidget { settings: ({demo: true}); bar: test.stockBar }
  property var denied: Plugin.BarWidget { settings: ({demo: true, hideWhenClear: true}); bar: test.replacementBar }
  // Use the real panel entry point but do not map a desktop window.
  property var panel: Plugin.Panel { service: test.service; bar: test.stockBar; anchorItem: test.widget }
  Timer { interval: 600; running: true; repeat: true; onTriggered: {
    test.ticks += 1
    if (test.ticks === 1) {
      test.require(test.widget.service === test.service, "stock bar did not receive shell-owned service")
      test.require(test.denied.service === null, "replacement bar has unauthorized service")
      // Drive the same finite-retry path synchronously rather than wait five seconds.
      for (var i = 0; i < 12; ++i) test.denied.resolveService()
      test.require(test.denied.serviceMissing && test.denied.barMood === "unavailable", "missing service looked clear")
      test.require(test.denied.idleLabel === "NO SERVICE" && test.denied.visible, "missing service indicator hidden")
      test.require(test.panel.prepareContent() !== null, "lazy panel content failed to instantiate")
      test.service.lastSuccessMs = Date.now()
      test.require(test.service.lastUpdated !== "", "live-locale date formatting failed")
      test.firstTimestamp = test.service.lastUpdated
      test.require(Commons.I18n.formatLocale === "en-US", "fixture did not start in English")
      test.languageFile.setText("da\\n")
      test.permitsService = true
      test.denied.retryService()
    } else {
      test.require(Commons.I18n.formatLocale === "da-DK", "locale did not follow live language change")
      test.require(test.service.lastUpdated !== test.firstTimestamp, "cached timestamp did not follow live locale")
      test.require(test.denied.service === test.service, "manual retry did not adopt shared service")
      test.require(test.denied.barMood === "demo", "recovered bar did not show shared demo state")
      test.require(test.denied.alertCount === test.widget.alertCount, "two bars don't share one model")
      console.log("PLUGIN_QML_OK", Commons.Color.foreground)
      Qt.quit()
    }
  } }
}
''')
    env = {**os.environ, 'HOME': str(home), 'XDG_CONFIG_HOME': str(home / '.config'),
           'XDG_STATE_HOME': str(home / '.local/state'), 'XDG_CACHE_HOME': str(home / '.cache'),
           'OMARCHY_PATH': str(shell.parent), 'OMARCHY_LANGUAGE_FILE': str(language),
           'PYTHONDONTWRITEBYTECODE': '1'}
    try:
        run = subprocess.run(['quickshell', '--no-color', '--path', str(output)],
                             env=env, capture_output=True, text=True, timeout=15)
    except subprocess.TimeoutExpired:
        print('QML smoke timed out; fixture:', output)
        return 1
    log = run.stdout + run.stderr
    (output / 'runtime.log').write_text(log)
    print(log)
    failed = run.returncode or 'PLUGIN_QML_OK' not in log or any(marker in log for marker in
        ('PLUGIN_QML_FAIL', 'ERROR:', 'ReferenceError:', 'TypeError:', 'Binding loop', 'Unable to assign', 'no signal of the target matches'))
    print('QML smoke ' + ('FAILED' if failed else 'passed') + '; fixture: ' + str(output))
    return int(bool(failed))


if __name__ == '__main__':
    raise SystemExit(main())
