// LiteGapps WebUI: root command bridge
//
// Adapted from js/utils/bridge.js of Yurikey Manager
// (https://github.com/Yurii0307/yurikey, GPL-3.0), like the rest of LiteGapps
// under the GNU GPL v3 or later.
//
// The root manager's WebUI (KernelSU, KernelSU Next, APatch, and MMRL or
// KsuWebUI on Magisk) gives the page `ksu.exec(cmd, options, callbackName)`,
// which runs a command as root and calls window[callbackName](code, stdout,
// stderr). Only the fixed commands in app.js go through here.
(function (global) {
  "use strict";

  function available() {
    return typeof global.ksu === "object" && global.ksu !== null && typeof global.ksu.exec === "function";
  }

  let counter = 0;

  function exec(command, timeout) {
    timeout = timeout || 15000;
    return new Promise((resolve, reject) => {
      if (!available()) {
        reject(new Error("no-bridge"));
        return;
      }
      const name = "lg_exec_" + Date.now() + "_" + (counter++);
      let done = false;
      const timer = setTimeout(() => {
        if (done) return;
        done = true;
        delete global[name];
        reject(new Error("timeout"));
      }, timeout);
      global[name] = (code, stdout, stderr) => {
        if (done) return;
        done = true;
        clearTimeout(timer);
        delete global[name];
        // older managers pass only stdout
        if (typeof stdout === "undefined" && typeof stderr === "undefined") {
          resolve({ code: 0, stdout: typeof code === "string" ? code : "", stderr: "" });
        } else {
          resolve({ code: Number(code) || 0, stdout: stdout || "", stderr: stderr || "" });
        }
      };
      try {
        global.ksu.exec(command, "{}", name);
      } catch (err) {
        done = true;
        clearTimeout(timer);
        delete global[name];
        reject(err);
      }
    });
  }

  // Open a link in the browser. Only https links, which app.js keeps in a
  // fixed list, and quoted for the shell.
  function openUrl(url) {
    if (!/^https:\/\/[A-Za-z0-9.\/_~-]+$/.test(url)) return;
    if (available()) {
      exec("am start -a android.intent.action.VIEW -d '" + url + "' >/dev/null 2>&1").catch(() => {});
    } else {
      global.open(url, "_blank", "noopener");
    }
  }

  global.Bridge = { available, exec, openUrl };
})(window);
