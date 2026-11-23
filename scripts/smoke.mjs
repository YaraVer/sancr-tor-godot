import { spawn } from "node:child_process";

const project = process.cwd();
const godot = process.env.GODOT_BIN ?? "C:/Tools/GodotJS/windows-editor-4.6.1-v8/godot.windows.editor.x86_64.exe";
const frames = process.env.SMOKE_FRAMES ?? "120";

const child = spawn(godot, ["--headless", "--path", project, `--quit-after`, frames], {
  stdio: ["ignore", "pipe", "pipe"],
});

let output = "";
child.stdout.on("data", (chunk) => {
  const text = String(chunk);
  output += text;
  process.stdout.write(text);
});
child.stderr.on("data", (chunk) => {
  const text = String(chunk);
  output += text;
  process.stderr.write(text);
});

child.on("exit", (code) => {
  const problems = [];
  if (/Uncaught|ReferenceError|TypeError|is not a constructor/i.test(output)) problems.push("JS exception");
  if (/\[jsb\]\[Error\]/i.test(output)) problems.push("GodotJS error");
  if (/Данные не загрузились/.test(output)) problems.push("data validation failed");
  if (code !== 0) problems.push(`exit code ${code}`);

  if (problems.length > 0) {
    console.error(`\nSMOKE FAILED: ${problems.join(", ")}`);
    process.exit(1);
  }
  console.log("\nSMOKE OK");
});
