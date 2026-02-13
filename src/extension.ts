import * as vscode from "vscode";
import { execFile, exec } from "child_process";
import * as path from "path";
import * as os from "os";

const output = vscode.window.createOutputChannel("Window Resizer");

function run(cmd: string, args: string[]): Promise<string> {
  output.appendLine(`> ${cmd} ${args.join(" ")}`);
  return new Promise((resolve, reject) => {
    execFile(cmd, args, { windowsHide: true }, (err, stdout, stderr) => {
      if (stdout) output.appendLine(stdout);
      if (stderr) output.appendLine(`[stderr] ${stderr}`);
      if (err) {
        output.appendLine(`[error] ${err.message}`);
        return reject(err);
      }
      resolve(stdout.trim());
    });
  });
}

function runShell(cmd: string): Promise<string> {
  output.appendLine(`> ${cmd}`);
  return new Promise((resolve, reject) => {
    exec(cmd, { windowsHide: true }, (err, stdout, stderr) => {
      if (stdout) output.appendLine(stdout);
      if (stderr) output.appendLine(`[stderr] ${stderr}`);
      if (err) {
        output.appendLine(`[error] ${err.message}`);
        return reject(err);
      }
      resolve(stdout.trim());
    });
  });
}

function getAppHint(): string {
  // Works for VS Code and forks (e.g., Antigravity)
  return (vscode.env.appName || "").trim();
}

function warnIfRemote() {
  // If you are in WSL/SSH/Codespaces etc., the window is not on the remote host.
  // This extension must run on the UI/local side: "extensionKind": ["ui"].
  if (vscode.env.remoteName) {
    output.appendLine(
      `[info] Remote host detected: ${vscode.env.remoteName}. ` +
      `This extension must run on the UI/local side to resize the window. ` +
      `Ensure package.json has "extensionKind": ["ui"] and install locally.`
    );
  }
}

async function resize(width: number, height: number) {
  const cfg = vscode.workspace.getConfiguration("windowResizer");
  const offsetX = cfg.get<number>("offsetX", 50);
  const offsetY = cfg.get<number>("offsetY", 50);

  const scriptsDir = path.join(__dirname, "..", "scripts");
  const platform = os.platform();
  const appHint = getAppHint();

  output.clear();
  output.show(true);
  output.appendLine(`Platform: ${platform}`);
  output.appendLine(`Host app: ${appHint || "(unknown)"}`);
  warnIfRemote();
  output.appendLine(`Resize: ${width}x${height} @ ${offsetX},${offsetY}`);

  try {
    if (platform === "win32") {
      const ps = path.join(scriptsDir, "resize-win.ps1");
      await run("powershell", [
        "-NoProfile",
        "-ExecutionPolicy", "Bypass",
        "-File", ps,
        "-AppHint", appHint,
        "-Width", String(width),
        "-Height", String(height),
        "-X", String(offsetX),
        "-Y", String(offsetY)
      ]);
    } else if (platform === "darwin") {
      const osa = path.join(scriptsDir, "resize-mac.applescript");
      // New style: <appName> <w> <h> <x> <y> (script is backward compatible)
      await run("osascript", [
        osa,
        appHint || "Visual Studio Code",
        width.toString(),
        height.toString(),
        offsetX.toString(),
        offsetY.toString()
      ]);
    } else {
      const sh = path.join(scriptsDir, "resize-linux.sh");
      // New style: <appHint> <w> <h> <x> <y> (script is backward compatible)
      // Quote app hint because it can include spaces.
      await runShell(`bash "${sh}" "${appHint}" ${width} ${height} ${offsetX} ${offsetY}`);
    }

    vscode.window.setStatusBarMessage(`Window resized to ${width}×${height}`, 2500);
  } catch (e: any) {
    vscode.window.showErrorMessage(`Resize failed: ${e.message}`);
  }
}

type MonitorPick = {
  variant: "current" | "primary" | "index";
  index?: number;
  label: string;
  detail?: string;
};

async function listWindowsMonitors(): Promise<
  Array<{ Index: number; Device: string; Primary: boolean; Bounds: any; WorkArea: any }>
> {
  const scriptsDir = path.join(__dirname, "..", "scripts");
  const ps = path.join(scriptsDir, "resize-win.ps1");
  const json = await run("powershell", [
    "-NoProfile",
    "-ExecutionPolicy", "Bypass",
    "-File", ps,
    "-ListMonitors"
  ]);
  try {
    return JSON.parse(json);
  } catch {
    return [];
  }
}

async function pickMonitor(): Promise<MonitorPick | undefined> {
  const monitors = await listWindowsMonitors();
  const items: (vscode.QuickPickItem & Partial<MonitorPick>)[] = [];

  items.push({ label: "Current monitor (window is on)", variant: "current" });
  items.push({ label: "Primary monitor", variant: "primary" });

  for (const m of monitors) {
    const tag = m.Primary ? "★ " : "";
    items.push({
      label: `${tag}Monitor ${m.Index}: ${m.Device}`,
      detail: `Bounds ${m.Bounds.Width}×${m.Bounds.Height} @ ${m.Bounds.X},${m.Bounds.Y} | WorkArea ${m.WorkArea.Width}×${m.WorkArea.Height}`,
      variant: "index",
      index: m.Index
    });
  }

  const pick = await vscode.window.showQuickPick(items, { placeHolder: "Choose a monitor to center on…" });
  return pick as MonitorPick | undefined;
}

async function resizeCenter(width: number, height: number, target?: MonitorPick) {
  const platform = os.platform();
  const scriptsDir = path.join(__dirname, "..", "scripts");
  const appHint = getAppHint();

  output.clear();
  output.show(true);
  output.appendLine(`Platform: ${platform}`);
  output.appendLine(`Host app: ${appHint || "(unknown)"}`);
  warnIfRemote();
  output.appendLine(`Resize & Center: ${width}x${height}`);

  try {
    if (platform === "win32") {
      const ps = path.join(scriptsDir, "resize-win.ps1");

      const args = [
        "-NoProfile",
        "-ExecutionPolicy", "Bypass",
        "-File", ps,
        "-AppHint", appHint,
        "-Width", String(width),
        "-Height", String(height)
      ];

      if (!target || target.variant === "current") {
        args.push("-CenterOn", "current");
      } else if (target.variant === "primary") {
        args.push("-CenterOn", "primary");
      } else if (target.variant === "index" && typeof target.index === "number") {
        args.push("-CenterOn", "index", "-MonitorIndex", String(target.index));
      }

      await run("powershell", args);
      vscode.window.setStatusBarMessage(`Window centered to ${width}×${height}`, 2500);
    } else {
      vscode.window.showInformationMessage("Centering is fully supported on Windows. On macOS/Linux, using configured offsets.");
      await resize(width, height);
    }
  } catch (e: any) {
    vscode.window.showErrorMessage(`Resize & Center failed: ${e.message}`);
  }
}

export function activate(context: vscode.ExtensionContext) {
  context.subscriptions.push(
    // Basic resize (offset-based for macOS/Linux; OS script for Windows)
    vscode.commands.registerCommand("windowResizer.resizePrompt", async () => {
      const w = await vscode.window.showInputBox({
        prompt: "Width in pixels",
        validateInput: v => (/^\d+$/.test(v) ? undefined : "Enter a positive integer")
      });
      if (!w) return;

      const h = await vscode.window.showInputBox({
        prompt: "Height in pixels",
        validateInput: v => (/^\d+$/.test(v) ? undefined : "Enter a positive integer")
      });
      if (!h) return;

      await resize(parseInt(w, 10), parseInt(h, 10));
    }),

    vscode.commands.registerCommand("windowResizer.resize1280x720", () => resize(1280, 720)),
    vscode.commands.registerCommand("windowResizer.resize1400x900", () => resize(1400, 900)),
    vscode.commands.registerCommand("windowResizer.resize1920x1080", () => resize(1920, 1080)),

    // Centered resize (Windows full; macOS/Linux fallback)
    vscode.commands.registerCommand("windowResizer.resizeCenterPrompt", async () => {
      const w = await vscode.window.showInputBox({
        prompt: "Width in pixels",
        validateInput: v => (/^\d+$/.test(v) ? undefined : "Enter a positive integer")
      });
      if (!w) return;

      const h = await vscode.window.showInputBox({
        prompt: "Height in pixels",
        validateInput: v => (/^\d+$/.test(v) ? undefined : "Enter a positive integer")
      });
      if (!h) return;

      if (os.platform() === "win32") {
        await resizeCenter(parseInt(w, 10), parseInt(h, 10));
      } else {
        await resize(parseInt(w, 10), parseInt(h, 10));
      }
    }),

    vscode.commands.registerCommand("windowResizer.resizeCenter1280x720", () => resizeCenter(1280, 720)),
    vscode.commands.registerCommand("windowResizer.resizeCenter1400x900", () => resizeCenter(1400, 900)),
    vscode.commands.registerCommand("windowResizer.resizeCenter1920x1080", () => resizeCenter(1920, 1080)),

    // Center on a chosen monitor (Windows)
    vscode.commands.registerCommand("windowResizer.resizeCenterOnMonitor", async () => {
      if (os.platform() !== "win32") {
        vscode.window.showInformationMessage("Monitor selection is available on Windows. Using offsets on this platform.");
        return;
      }

      const pick = await pickMonitor();
      if (!pick) return;

      const w = await vscode.window.showInputBox({
        prompt: "Width in pixels",
        value: "1280",
        validateInput: v => (/^\d+$/.test(v) ? undefined : "Enter a positive integer")
      });
      if (!w) return;

      const h = await vscode.window.showInputBox({
        prompt: "Height in pixels",
        value: "720",
        validateInput: v => (/^\d+$/.test(v) ? undefined : "Enter a positive integer")
      });
      if (!h) return;

      await resizeCenter(parseInt(w, 10), parseInt(h, 10), pick);
    })
  );
}

export function deactivate() { }
