import { spawn } from "node:child_process";

const project = process.cwd();
const godot = process.env.GODOT_BIN ?? "C:/Tools/GodotJS/windows-editor-4.6.1-v8/godot.windows.editor.x86_64.exe";

const child = spawn(godot, ["--path", project, "--editor"], { stdio: "inherit" });
child.on("exit", (code) => process.exit(code ?? 0));
